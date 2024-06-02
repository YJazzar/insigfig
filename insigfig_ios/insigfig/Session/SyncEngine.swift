//
//  SyncEngine.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//

import Combine
import CoreData
import Foundation
import Photos
import SwiftUI

class SyncEngineStatus: ObservableObject {
    enum NetworkActivity {
        case inProgressUpload
        case inProgressDownload
        case idle
    }

    @Published private(set) var networkActivity: NetworkActivity = .idle
    @Published private(set) var completedPendingRecords: Int? = nil
    @Published private(set) var totalPendingRecords: Int? = nil

    public func setNetworkStatus(_ status: NetworkActivity) async {
        await MainActor.run {
            withAnimation {
                self.completedPendingRecords = nil
                self.totalPendingRecords = nil
                self.networkActivity = status
            }
        }
    }

    public func updatePendingRecordCount(completed completedPendingRecords: Int?, total totalPendingRecords: Int) async {
        await MainActor.run {
            withAnimation {
                self.completedPendingRecords = completedPendingRecords
                self.totalPendingRecords = totalPendingRecords
            }
        }
    }

    public func onIncrementCompletedRecords(by incrementCount: Int = 1) async {
        await MainActor.run {
            withAnimation {
                self.completedPendingRecords = (self.completedPendingRecords ?? 0) + incrementCount
                assert((self.completedPendingRecords ?? 0) <= (self.totalPendingRecords ?? 0))
            }
        }
    }
}

/// All the public functions that views are expected to call into
actor SyncEngine: ObservableObject {
    private let logger = LoggerFactory("SyncEngineStatus")

    @MainActor @Published private(set) var engineStatus = SyncEngineStatus()

    let server: ServerConnection
    let userState: UserInfo
    let userSettings: UserSettings
    let inSigOverlays: InSigOverlays
    let envManager: EnvironmentManager

    init(connection: ServerConnection, userState: UserInfo, userSettings: UserSettings, inSigOverlays: InSigOverlays, envManager: EnvironmentManager) {
        self.server = connection
        self.userState = userState
        self.userSettings = userSettings
        self.inSigOverlays = inSigOverlays
        self.envManager = envManager
    }

    public func quickSync(_ type: SyncPlan.SyncDataType) async -> Bool {
        self.logger.info("QuickSync initiated")

        // First send any pending changes
        let uploadResultError = await self.sendChangesToServer(type)
        if uploadResultError != nil {
            return false
        }

        // Then get any new updates if the prev operation worked
        let downloadResult = await self.requestUpdatesFromServer(type)
        if case .failure = downloadResult {
            return false
        }

        self.logger.info("QuickSync finished successfully")

        return true
    }

    public func sendChangesToServer(_ type: SyncPlan.SyncDataType) async -> InSigError? {
        let backgroundContext = InSigfigPersistenceController.getNewBackgroundContext()

        await self.engineStatus.setNetworkStatus(.inProgressUpload)
        let response = await self.sendRecordChanges(backgroundContext: backgroundContext, type)
        await self.engineStatus.setNetworkStatus(.idle)

        return response
    }

    public func requestUpdatesFromServer(_ type: SyncPlan.SyncDataType) async -> InSigResult<SyncPackets.UploadRequest>? {
        let backgroundContext = InSigfigPersistenceController.getNewBackgroundContext()

        await self.engineStatus.setNetworkStatus(.inProgressDownload)
        let response = await self.downloadNewServerChanges(vc: backgroundContext, type)
        await self.engineStatus.setNetworkStatus(.idle)

        return response
    }

    /// If we expect the app to switch to a different environment, then this function should be run to make sure things get saved
    ///  off to the server we're switching away from
    ///  - Returns true if we successfully saved off all the data to the active server (before the switch), false if an error occurred
    public func prepareDataForEnvironmentSwitch(backgroundContext vc: NSManagedObjectContext, isOnline: Bool) async throws {
//        throw EnvironmentManagerError.invalidEnvironmentID // test code to show the failure message when something wrong happens here.

        if isOnline {
            let responseErr = await self.sendRecordChanges(backgroundContext: vc, .all)

            if responseErr != nil {
                throw EnvironmentManagerError.serverSyncFailed
            }
        }

        await vc.perform {
            // Clear the server ID on the device token
            let device = DeviceSyncState.getOrCreateDeviceState(vc: vc)
//            device.clientDeviceId = UUID()
            device.serverDeviceId = nil
            device.lastSyncedAt = nil
            device.fetchAllDataFromServer = true
            CoreDataUtils.safeSaveChanges(vc)

            // Delete all relevant records and data
            self.deleteClonedAssetData(vc)
            self.deleteAllRecords(vc)
            CoreDataUtils.safeSaveChanges(vc)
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
        CoreDataUtils.deleteEntity(vc, using: MoneyTransactionRecord.fetchRequest())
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
    private func sendRecordChanges(backgroundContext vc: NSManagedObjectContext, _ type: SyncPlan.SyncDataType) async -> InSigError? {
        // Make sure the device is registered with the server before we do anything
        guard await self.registerDevice(vc: vc) else { return .none }

        // plan out what needs to be sent
        let syncPlan = await SyncPlan.createPlan(backgroundContext: vc, type)
        await self.engineStatus.updatePendingRecordCount(completed: 0, total: syncPlan.getTotalRecordCount())
        self.logger.info("SyncPlan created. Sending \(syncPlan.assetSet.count) AssetRecords, \(syncPlan.recipeSet.count) RecipeRecords, and \(syncPlan.categorySet.count) CategoryRecords")

        // Send all images and videos individually since those can be large
        let assetSyncResultError = await self.sendChangedAssets(vc, syncPlan)
        guard assetSyncResultError == nil else { return assetSyncResultError }

        // Send all other data
        let (syncPacket, syncCache) = await SyncPackets.UploadRequest.create(vc, plan: syncPlan)
        guard syncPacket.totalRecordCount() > 0 else { return nil }
        let result = await self.sendSyncUploadRequest(req: syncPacket)
        return await self.handleSyncResponse(vc, response: result, cache: syncCache)
    }

    private func sendChangedAssets(_ vc: NSManagedObjectContext, _ syncPlan: SyncPlan) async -> InSigError? {
//        try? await withThrowingTaskGroup(of: (InSigError?).self) { group in
//            // Sync all assets one-by-one
//            for assetRecordObjectId in syncPlan.assetSet {
//                let wasAdded = group.addTaskUnlessCancelled {
//                    let error = await self.uploadSingleAssetRecord(vc, assetObjectId: assetRecordObjectId)
//                    return error
//                }
//                if !wasAdded { break }
//            }
//
//            for try await error in group {
//                if error != nil {
//                    group.cancelAll()
//                }
//            }
//        }
        self.logger.info("Sending all assets to server")

        // Sync all assets one-by-one
        for assetRecordObjectId in syncPlan.assetSet {
            let error = await self.uploadSingleAssetRecord(vc, assetObjectId: assetRecordObjectId)
            if error != nil {
                self.logger.error("Error while sending assets. Early quiting")
                return error
            }
        }

        self.logger.debug("Finished sending all assets")
        return nil
    }

    private func registerDevice(vc: NSManagedObjectContext) async -> Bool {
        self.logger.trace("SyncEngine.registerDevice() running")
        let (deviceObjectId, codedDeviceState) = await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            return (deviceState.objectID, CR_DeviceSyncState.toCodable(fromRecord: deviceState))
        }

        // Send to server if we need to
        guard codedDeviceState?.serverDeviceId == nil else { return true }
        self.logger.info("Registering device now")
        let result: InSigResult<CR_DeviceSyncState> = await self.server.sendPostReq(.registerDevice, body: codedDeviceState)

        // Parse response
        if case .success(let syncResponse) = result {
            await vc.perform {
                // Update the device state based on what the server says
                _ = syncResponse.payload.mergeToRecord(vc: vc, destRecordId: deviceObjectId)
                CoreDataUtils.safeSaveChanges(vc)
            }
            self.logger.debug("Finished registering device")
            return true
        }

        if case .failure(let inSigError) = result {
            print(inSigError)
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
        }

        return false
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private func uploadSingleAssetRecord(_ vc: NSManagedObjectContext, assetObjectId: NSManagedObjectID) async -> InSigError? {
        let uploadInfo: (SyncPacketCache?, CR_AssetRecord?, CR_DeviceSyncState?) = await vc.perform {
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

            guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetRecord) else { return (nil, nil, nil) }

            let syncCache = SyncPacketCache(deviceStateObjectId: deviceState.objectID)
            syncCache.addToCacheMap(syncableRecord: assetRecord)

            return (syncCache, codedRecord, cr_deviceState)
        }

        // Create the packet
        guard let syncCache = uploadInfo.0 else { return nil }
        guard let codedRecord = uploadInfo.1 else { return nil }
        guard let cr_deviceState = uploadInfo.2 else { return nil }
//        guard let imageData = await PhotoUtils.loadImageData(codedAsset: codedRecord) else { return nil }
        let uploadRequest = SyncPackets.AssetUploadRequest(deviceSyncState: cr_deviceState, asset: codedRecord)

        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [codedRecord.originalIdentifier!], options: nil).firstObject else { return nil }
        guard let assetUrl = await PhotoUtils.getImageURL(asset: asset) else { return nil }
        debugPrint(assetUrl, asset)

        // Send to server
        let result: InSigResult<SyncPackets.UploadResponse> = await self.server.sendAssetRecord(assetPacket: uploadRequest, dataFilePath: assetUrl)

        // Parse response
        if case .failure(let inSigError) = result {
            return inSigError
        }

        if case .success(let syncResponse) = result {
            await vc.perform {
                self.parseSyncResponse(vc, syncResponse: syncResponse.payload, cache: syncCache)
                CoreDataUtils.safeSaveChanges(vc)
            }
            await self.engineStatus.onIncrementCompletedRecords()
        }

        return nil
    }

    private func sendSyncUploadRequest(req packet: SyncPackets.UploadRequest) async -> InSigResult<SyncPackets.UploadResponse>? {
        self.logger.debug("Sending other records to server")
        do {
            let result: InSigResult<SyncPackets.UploadResponse> = await server.sendPostReq(.sendSyncPacket, body: packet)
            return result
        } catch {
            _ = InSigError.create(
                title: "Could not send a sync packet.",
                msg: "Maybe we failed to encode the sync packet into JSON?",
                inner_err: String(describing: error)
            )
        }
        self.logger.debug("Finished sending records to server")
        return nil
    }

    private func handleSyncResponse(_ vc: NSManagedObjectContext, response: InSigResult<SyncPackets.UploadResponse>?, cache: SyncPacketCache) async -> InSigError? {
        if let result = response {
            if case .failure(let inSigError) = result {
                self.logger.error("Sync upload resulted in an error")
                return inSigError
//                print(inSigError)
//                print((inSigError.call_stack ?? []).joined(separator: "\n"))
            }

            if case .success(let syncResponse) = result {
                await vc.perform {
                    self.parseSyncResponse(vc, syncResponse: syncResponse.payload, cache: cache)
                }
                await self.engineStatus.onIncrementCompletedRecords(by: syncResponse.payload.syncTokens.count)
                self.logger.info("Finished syncing records")
            }
        }
        return nil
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
        _ = serverSyncToken.mergeToRecord(vc: vc, destRecordId: record?.syncToken?.objectID)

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
            let result: InSigResult<SyncPackets.UploadRequest> = await server.sendPostReq(.getDeviceUpdates, body: request)
            return result
        } catch {
            _ = InSigError.create(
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
            deviceSyncState.fetchAllDataFromServer = false // Now that we finished downloading records, we won't need this flag

            // Merge categories
            for categoryToSave in response.categoryDeltas {
                _ = categoryToSave.mergeToRecord(vc: vc, destRecordId: nil)
            }

            // Merge assets
            for assetToSave in response.assetDeltas {
                let assetRecord = assetToSave.mergeToRecord(vc: vc, destRecordId: nil)
                if !assetRecord.assetDataAlreadyExistsOnDevice(deviceServerId: deviceSyncState.serverDeviceId) {
                    assetRecord.markAssetAsStale()
                }
            }

            // Merge recipes
            for recipeToSave in response.recipeDeltas {
                _ = recipeToSave.mergeToRecord(vc: vc, destRecordId: nil)
            }

            // merge money transactions
            for moneyTrxToSave in response.moneyTrxDeltas {
                _ = moneyTrxToSave.mergeToRecord(vc: vc, destRecordId: nil)
            }

            CoreDataUtils.safeSaveChanges(vc)
        }
    }

    /// Downloads the assets data to store on the device (ex: an image that was uploaded from a different device)
    /// - Parameter vc: managed object context for all core data stuff
    /// - Returns: The error if something bad happened. Returns `nil` if nothing went wrong
    private func downloadAssets(_ vc: NSManagedObjectContext) async -> InSigError? {
//        try? await Task.sleep(nanoseconds: 1000)
        let downloadRequests = await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            let cr_deviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState)

            // Find all assets that we have that need to be updated from the server
            let staleAssets = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: AssetRecord.fetchAllStaleAssetsRequest())
            let downloadRequests: [SyncPackets.AssetDownloadRequest] = staleAssets.compactMap { assetToDownload in
                guard assetToDownload.syncToken != nil else { return nil }
                guard assetToDownload.assetDataAlreadyExistsOnDevice(deviceServerId: deviceState.serverDeviceId) == false else { return nil }

                // Create the packet
                guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetToDownload) else { return nil }
                let assetSyncPacket = SyncPackets.AssetDownloadRequest(deviceSyncState: cr_deviceState, asset: codedRecord, assetRecordObjectId: assetToDownload.objectID)
                return assetSyncPacket
            }
            return downloadRequests
        }

        guard !downloadRequests.isEmpty else { return nil }
        await self.engineStatus.updatePendingRecordCount(completed: 0, total: downloadRequests.count)

        // Sync all assets one-by-one
        for request in downloadRequests {
            if let error = await self.downloadSingleAsset(vc, req: request) {
                return error
            }
        }
        return nil
    }

    private func downloadSingleAsset(_ vc: NSManagedObjectContext, req: SyncPackets.AssetDownloadRequest) async -> InSigError? {
        guard let assetObjectId = req.assetRecordObjectId else {
            return InSigError.create(
                title: "An asset object ID was supposed to be passed in",
                msg: "Did you forget to set the property when creating the request?"
            )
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
            await self.engineStatus.onIncrementCompletedRecords()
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
            let context = InSigfigPersistenceController.getNewBackgroundContext()
            await self.inSigOverlays.showShield()
            do {
                // Sync all changes to the server
                try await self.prepareDataForEnvironmentSwitch(backgroundContext: context, isOnline: true)
                try await self.onSwitchEnvironmentCore(using: newServerId)
            } catch {
                // If we failed to make the switch, then just revert back the switch
                self.revertServerUserDefaultAndShowFailure()
                _ = InSigError.create(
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
            let context = InSigfigPersistenceController.getNewBackgroundContext()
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
