//
//  SyncEngine.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//

import Combine
import CoreData
import Foundation
import SwiftUI

/// All the public functions that views are expected to call into
actor SyncEngine: ObservableObject {
    public var mainObjectContext: NSManagedObjectContext

    @MainActor @Published private(set) var isUploadInProgress: Bool = false
    @MainActor @Published private(set) var isDownloadInProgress: Bool = false

    let server: ServerConnection
    let userState: UserInfo
    let userSettings: UserSettings
    let inSigOverlays: InSigOverlays
    let envManager: EnvironmentManager

    init(connection: ServerConnection, userState: UserInfo, userSettings: UserSettings, inSigOverlays: InSigOverlays, envManager: EnvironmentManager) {
        self.mainObjectContext = PersistenceController.getViewContext()
        self.server = connection
        self.userState = userState
        self.userSettings = userSettings
        self.inSigOverlays = inSigOverlays
        self.envManager = envManager
    }

    public func quickSync(_ type: SyncPlan.SyncDataType) async -> Bool {
        // First send any pending changes
        let uploadResult = await self.sendChangesToServer(type)
        if case .failure = uploadResult {
            return false
        }

        // Then get any new updates if the prev operation worked
        let downloadResult = await self.requestUpdatesFromServer(type)
        if case .failure = downloadResult {
            return false
        }

        return true
    }

    public func sendChangesToServer(_ type: SyncPlan.SyncDataType) async -> InSigResult<SyncPackets.UploadResponse>? {
        let backgroundContext = PersistenceController.getNewBackgroundContext()

        await MainActor.run { self.isUploadInProgress = true }
        let response = await self.sendRecordChanges(backgroundContext: backgroundContext, type)
        await MainActor.run { self.isUploadInProgress = false }

        return response
    }

    public func requestUpdatesFromServer(_ type: SyncPlan.SyncDataType) async -> InSigResult<SyncPackets.UploadRequest>? {
        let backgroundContext = PersistenceController.getNewBackgroundContext()

        await MainActor.run { self.isDownloadInProgress = true }
        let response = await self.downloadNewServerChanges(vc: backgroundContext, type)
        await MainActor.run { self.isDownloadInProgress = false }

        return response
    }

    /// If we expect the app to switch to a different environment, then this function should be run to make sure things get saved
    ///  off to the server we're switching away from
    ///  - Returns true if we successfully saved off all the data to the active server (before the switch), false if an error occurred
    public func prepareDataForEnvironmentSwitch(backgroundContext vc: NSManagedObjectContext, isOnline: Bool) async throws {
//        throw EnvironmentManagerError.invalidEnvironmentID // test code to show the failure message when something wrong happens here.

        if isOnline {
            let response = await self.sendRecordChanges(backgroundContext: vc, .all)

            if case .failure = response {
                throw EnvironmentManagerError.serverSyncFailed
            }
        }

        await vc.perform {
            // Clear the server ID on the device token
            let device = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            device.serverDeviceId = nil
            device.lastSyncedAt = nil

            // Delete all relevant records and data
            self.deleteClonedAssetData(vc)
            self.deleteAllRecords(vc)
        }
    }

    /// Deletes all the image data in the file system for cloned assets
    private func deleteClonedAssetData(_ vc: NSManagedObjectContext) {
        let clonedAssets = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: AssetRecord.fetchClonedAssetsRequest())
        for singleAsset in clonedAssets {
            singleAsset.cleanUpClonedAssetData()
        }
    }

    public func deleteAllRecords(_ vc: NSManagedObjectContext) {
        CoreDataUtils.deleteEntity(vc, using: RecipeRecord.fetchRequest())
        CoreDataUtils.deleteEntity(vc, using: CategoryRecord.fetchRequest())
        CoreDataUtils.deleteEntity(vc, using: SyncToken.fetchRequest())
        CoreDataUtils.deleteEntity(vc, using: AssetRecord.fetchRequest())
        CoreDataUtils.safeSaveChanges(vc)
    }
}

// MARK: Syncing logic

private extension SyncEngine {
    /// Registers the device with the server if needed. Then sends all syncable records that need to be sent
    ///
    /// Current record types synced with the server:
    /// - Asset records
    /// - Recipe records
    /// - Category records
    private func sendRecordChanges(backgroundContext vc: NSManagedObjectContext, _ type: SyncPlan.SyncDataType) async -> InSigResult<SyncPackets.UploadResponse>? {
        // Make sure the device is registered with the server before we do anything
        guard await self.registerDevice(vc: vc) else { return .none }

        // plan out what needs to be sent
        let syncPlan = await SyncPlan.createPlan(backgroundContext: vc, type)

        // Send all images and videos individually since those can be large
        await self.sendChangedAssets(vc, syncPlan)

        // Send all other data
        let (syncPacket, syncCache) = await SyncPackets.UploadRequest.create(vc, plan: syncPlan)
        let result = await self.sendSyncUploadRequest(req: syncPacket)
        await self.handleSyncResponse(vc, response: result, cache: syncCache)
        return result
    }

    private func sendChangedAssets(_ vc: NSManagedObjectContext, _ syncPlan: SyncPlan) async {
        try? await withThrowingTaskGroup(of: (InSigError?).self) { group in
            // Sync all assets one-by-one
            for assetRecordObjectId in syncPlan.assetSet {
                let wasAdded = group.addTaskUnlessCancelled {
                    let error = await self.uploadSingleAssetRecord(vc, assetObjectId: assetRecordObjectId)
                    return error
                }
                if !wasAdded { break }
            }

            for try await error in group {
                if let error {
                    group.cancelAll()
                }
            }
        }
    }

    private func registerDevice(vc: NSManagedObjectContext) async -> Bool {
        let (deviceObjectId, codedDeviceState) = await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            return (deviceState.objectID, CR_DeviceSyncState.toCodable(fromRecord: deviceState))
        }

        // Send to server if we need to
        guard codedDeviceState?.serverDeviceId == nil else { return true }
        let result: InSigResult<CR_DeviceSyncState> = await self.server.sendPostReq(.registerDevice, json: codedDeviceState)

        // Parse response
        if case .success(let syncResponse) = result {
            return await vc.perform {
                // Update the device state based on what the server says
                _ = syncResponse.payload.mergeToRecord(vc: vc, destRecordId: deviceObjectId)
                CoreDataUtils.safeSaveChanges(vc)
                return true
            }
        }

        if case .failure(let inSigError) = result {
            print(inSigError)
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
        }

        return false
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private func uploadSingleAssetRecord(_ vc: NSManagedObjectContext, assetObjectId: NSManagedObjectID) async -> InSigError? {
        let uploadInfo: (SyncPacketCache?, SyncPackets.AssetUploadRequest?, Data?) = await vc.perform {
            guard let assetRecord: AssetRecord = CoreDataUtils.loadRecord(vc, using: assetObjectId) else { return (nil, nil, nil) }
            guard let syncToken = assetRecord.syncToken else { return (nil, nil, nil) }
            guard syncToken.isTokenOutOfDate() else { return (nil, nil, nil) }

            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            let cr_deviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState)

            // If the asset was created before the device ID was created, then lets set the src device ID now
            if assetRecord.srcServerDeviceId == nil {
                assetRecord.srcServerDeviceId = deviceState.serverDeviceId
            }
            syncToken.syncStatus = .isSyncing
            CoreDataUtils.safeSaveChanges(vc)

            // Create the packet
            guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetRecord) else { return (nil, nil, nil) }
            guard let imageData = assetRecord.loadAssetData() else { return (nil, nil, nil) }
            let uploadRequest = SyncPackets.AssetUploadRequest(deviceSyncState: cr_deviceState, asset: codedRecord)

            let syncCache = SyncPacketCache(deviceStateObjectId: deviceState.objectID)
            syncCache.addToCacheMap(syncableRecord: assetRecord)

            return (syncCache, uploadRequest, imageData)
        }

        // Send to server
        guard let syncCache = uploadInfo.0 else { return nil }
        guard let uploadRequest = uploadInfo.1 else { return nil }
        guard let imageData = uploadInfo.2 else { return nil }
        let result: InSigResult<SyncPackets.UploadResponse> = await self.server.sendAssetRecord(assetPacket: uploadRequest, data: imageData)

        // Parse response
        if case .failure(let inSigError) = result {
            return inSigError
        }

        if case .success(let syncResponse) = result {
            await vc.perform {
                self.parseSyncResponse(vc, syncResponse: syncResponse.payload, cache: syncCache)
                CoreDataUtils.safeSaveChanges(vc)
            }
        }

        return nil
    }

    private func sendSyncUploadRequest(req packet: SyncPackets.UploadRequest) async -> InSigResult<SyncPackets.UploadResponse>? {
        do {
            let jsonEncoder = ServerConnection.createEncoder()
            let jsonData = try jsonEncoder.encode(packet)
            let result: InSigResult<SyncPackets.UploadResponse> = await server.sendPostReq(.sendSyncPacket, body: jsonData, isJsonData: true)
            return result
        } catch {
            _ = InSigError(
                title: "Could not send a sync packet.",
                msg: "Maybe we failed to encode the sync packet into JSON?",
                inner_err: String(describing: error)
            )
        }

        return nil
    }

    private func handleSyncResponse(_ vc: NSManagedObjectContext, response: InSigResult<SyncPackets.UploadResponse>?, cache: SyncPacketCache) async {
        if let result = response {
            if case .failure(let inSigError) = result {
                print(inSigError)
                print((inSigError.call_stack ?? []).joined(separator: "\n"))
            }

            if case .success(let syncResponse) = result {
                await vc.perform {
                    self.parseSyncResponse(vc, syncResponse: syncResponse.payload, cache: cache)
                }
            }
        }
    }

    /// Once we confirmed that a successful sync action happened, this function will parse the data returned by the server
    /// This is where we update all the sync tokens to match the server, and we clean up data that should be deleted
    private func parseSyncResponse(_ vc: NSManagedObjectContext, syncResponse: SyncPackets.UploadResponse, cache: SyncPacketCache) {
        // Update the device state based on what the server says
        _ = syncResponse.deviceSyncState.mergeToRecord(vc: vc, destRecordId: cache.deviceStateObjectId)

        // For each syncToken passed back in the response, merge the changes in:
        for serverToken in syncResponse.syncTokens {
            // Get the SyncableRecord to avoid an extra fetch if possible
            let record = cache.getRecordFromCache(vc, tokenRefId: serverToken.id)
            self.updateSyncTokenAndMergeRecord(serverSyncToken: serverToken, record: record, vc: vc)
        }

        CoreDataUtils.safeSaveChanges(vc)
    }

    private func updateSyncTokenAndMergeRecord(serverSyncToken: CR_SyncToken, record: SyncableRecord?, vc: NSManagedObjectContext) {
        // Get the SyncableRecord to avoid an extra fetch if possible
        let _updatedSyncToken = serverSyncToken.mergeToRecord(vc: vc, destRecordId: record?.syncToken?.objectID)

        // If the record was marked for hardDeletion, and the server accepted it (we know the server accepted the
        // hard deletion because the sync token returned by the server has a hard deleted timestamp), then we
        // should actually finish off hard deleting the record from here
        if let record, record.syncToken?.hardDeletedAt != nil {
            vc.delete(record)
        }
    }
}

// MARK: Download updates

private extension SyncEngine {
    private func downloadNewServerChanges(vc: NSManagedObjectContext, _ type: SyncPlan.SyncDataType) async -> InSigResult<SyncPackets.UploadRequest>? {
        let downloadRequest: SyncPackets.DownloadRequest? = await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            guard let codedDeviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState) else { return nil }
            return SyncPackets.DownloadRequest(deviceSyncState: codedDeviceState, dataType: type)
        }

        guard let downloadRequest else { return nil }
        guard let serverResponse = await self.sendDownloadRequest(using: downloadRequest) else { return nil }

        if case .failure(let inSigError) = serverResponse {
            print(inSigError)
            print()
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
        }

        if case .success(let inSigSuccess) = serverResponse {
            await self.mergeNewDeltas(vc, using: inSigSuccess.payload)
            let result = await self.downloadAssets(vc) // TODO: maybe there's a better way to do this than having to refetch all the assets again
            if let result { return .failure(result) }
        }

        return serverResponse
    }

    private func sendDownloadRequest(using request: SyncPackets.DownloadRequest) async -> InSigResult<SyncPackets.UploadRequest>? {
        do {
            let jsonData = try ServerConnection.createEncoder().encode(request)
            let result: InSigResult<SyncPackets.UploadRequest> = await server.sendPostReq(.getDeviceUpdates, body: jsonData, isJsonData: true)
            return result
        } catch {
            _ = InSigError(
                title: "Could not send a download sync request.",
                msg: "Maybe we failed to encode the sync packet into JSON?",
                inner_err: String(describing: error)
            )
        }

        return nil
    }

    private func mergeNewDeltas(_ vc: NSManagedObjectContext, using response: SyncPackets.DownloadResponse) async {
        await vc.perform {
            guard let deviceSyncState = response.deviceSyncState?.mergeToRecord(vc: vc, destRecordId: nil) else { return }

            // Merge each category as necessary:
            for categoryToSave in response.categoryDeltas {
                _ = categoryToSave.mergeToRecord(vc: vc, destRecordId: nil)
            }

            for assetToSave in response.assetDeltas {
                let assetRecord = assetToSave.mergeToRecord(vc: vc, destRecordId: nil)

                // Make sure we clean up any stale data if this token is no longer owned by the device
                if assetRecord.srcServerDeviceId != deviceSyncState.serverDeviceId {
                    assetRecord.cleanUpClonedAssetData()
                    assetRecord.needsUpdateFromServer = true
                    assetRecord.isClonedAsset = true
                }
            }

            for recipeToSave in response.recipeDeltas {
                _ = recipeToSave.mergeToRecord(vc: vc, destRecordId: nil)
            }

            CoreDataUtils.safeSaveChanges(vc)
        }
    }

    /// Downloads the assets data to store on the device (ex: an image that was uploaded from a different device)
    /// - Parameter vc: managed object context for all core data stuff
    /// - Returns: The error if something bad happened. Returns `nil` if nothing went wrong
    private func downloadAssets(_ vc: NSManagedObjectContext) async -> InSigError? {
        try? await Task.sleep(nanoseconds: 1000)
        let downloadRequests = await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            let cr_deviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState)

            // Find all assets that we have that need to be updated from the server
            let staleAssets = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: AssetRecord.fetchAllStaleAssetsRequest())
            let downloadRequests: [SyncPackets.AssetDownloadRequest] = staleAssets.compactMap { assetToDownload in
                guard let _syncToken = assetToDownload.syncToken else { return nil }
                guard assetToDownload.srcServerDeviceId != deviceState.serverDeviceId else { return nil }

                // Create the packet
                guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetToDownload) else { return nil }
                let assetSyncPacket = SyncPackets.AssetDownloadRequest(deviceSyncState: cr_deviceState, asset: codedRecord, assetRecordObjectId: assetToDownload.objectID)
                return assetSyncPacket
            }
            return downloadRequests
        }

        return try? await withThrowingTaskGroup(of: (InSigError?).self) { group in
            // Sync all assets one-by-one
            for request in downloadRequests {
                let wasAdded = group.addTaskUnlessCancelled {
                    let error = await self.downloadSingleAsset(vc, req: request)
                    return error
                }
                if !wasAdded { break }
            }

            for try await error in group {
                if let error {
                    group.cancelAll()
                    return error
                }
            }

            return nil
        }
    }

    private func downloadSingleAsset(_ vc: NSManagedObjectContext, req: SyncPackets.AssetDownloadRequest) async -> InSigError? {
        guard let assetObjectId = req.assetRecordObjectId else {
            return InSigError(title: "An asset object ID was supposed to be passed in", msg: "Did you forget to set the property when creating the request?")
        }
        // Send to server
        let result: InSigResultNoSuccessWrapper<Data> = await self.server.downloadAssetData(assetPacket: req)

        // Parse response
        if case .failure(let inSigError) = result {
            print(inSigError)
            print()
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
            return inSigError
        }

        if case .success(let assetData) = result {
            await vc.perform {
                let assetRecord: AssetRecord? = CoreDataUtils.loadRecord(vc, using: assetObjectId)
                assert(assetRecord != nil, "How did we just try to download an asset if there's no record of it in CoreData?")
                assetRecord!.onDownloadedDataFromServer(vc, assetData: assetData)
            }
        }
        return nil
    }
}

// MARK: Env Switching logic
extension SyncEngine {
    // TODO: rename to handleChange...
    public func trySwitchEnvironment(oldServerId: Int, newServerId: Int) {
        // If the environment we're switching to is the same one that's currently active, then there's nothing to do
        guard oldServerId != newServerId else { return }
        guard newServerId != self.envManager.activeEnvironmentId else { return }

        if self.userState.status == .authenticated {
            self.continueOnlineEnvironmentSwitch(oldServerId, newServerId)
        } else {
            self.askOfflineEnvironmentSwitch(oldServerId, newServerId)
        }
    }

    /// When the user is trying to switch environments and they are online, this function will handle syncing deltas and cleans up the CoreData database
    /// - Parameters:
    ///   - oldServerId: The environment ID that the device is currently connected to
    ///   - newServerId: The environment ID that the user is trying to switch to
    private func continueOnlineEnvironmentSwitch(_ oldServerId: Int, _ newServerId: Int) {
        Task {
            let context = PersistenceController.getNewBackgroundContext()
            await self.inSigOverlays.showShield()
            do {
                // Sync all changes to the server
                try await self.prepareDataForEnvironmentSwitch(backgroundContext: context, isOnline: true)
                try await self.onSwitchEnvironmentCore(using: newServerId)
            } catch {
                // If we failed to make the switch, then just revert back the switch
                self.revertServerUserDefaultAndShowFailure()
                _ = InSigError(
                    title: "Couldn't switch from the environment ID [\(oldServerId)] to the ID [\(newServerId)]",
                    msg: "It's possible that the pre-switch sync failed, or we were trying to switch to a non-valid server ID. Check what exception was thrown",
                    inner_err: String(describing: error)
                )
            }
            await self.inSigOverlays.hideShield()
        }
    }

    private func revertServerUserDefaultAndShowFailure() {
        // Technically nothing needs be done since we didn't modify anything in envManager
    }

    private func askOfflineEnvironmentSwitch(_ oldServerId: Int, _ newServerId: Int) {
        // Before we show the alert, set up the subscriber to handle the user's action
        Task {
            let returnValue = await self.inSigOverlays.showAlert(using: InSigAlerts.ForceSwitchEnvAlert())
            switch returnValue {
            case .continueAction:
                self.continueOfflineEnvironmentSwitch(oldServerId, newServerId)
            case .stopAction:
                self.revertServerUserDefaultAndShowFailure()
            }
        }
    }

    private func continueOfflineEnvironmentSwitch(_ oldServerId: Int, _ newServerId: Int) {
        Task {
            let context = PersistenceController.getNewBackgroundContext()
            await self.inSigOverlays.showShield()
            try await self.prepareDataForEnvironmentSwitch(backgroundContext: context, isOnline: false)
            try await self.onSwitchEnvironmentCore(using: newServerId)
            await self.inSigOverlays.hideShield()
        }
    }

    /// Logic to run when the environment is switching (logs out user)
    /// - Parameter newServerId: The new server ID that we are about to switch to
    private func onSwitchEnvironmentCore(using newServerId: Int) async throws {
        // logs out the user
        await self.userState.setStatus(to: .notSignedIn)

        // For the active environment, make sure we actually change the environment reference in its respective manager
        try self.envManager.switchToEnvironment(usingId: newServerId)
    }
}
