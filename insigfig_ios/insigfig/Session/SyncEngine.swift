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

    private(set) var isUploadInProgress: Bool
    private(set) var isDownloadInProgress: Bool

    let server: ServerConnection
    let userState: UserInfo
    let userSettings: UserSettings
    let inSigOverlays: InSigOverlays
    let envManager: EnvironmentManager

    init(connection: ServerConnection, userState: UserInfo, userSettings: UserSettings, inSigOverlays: InSigOverlays, envManager: EnvironmentManager) {
        self.mainObjectContext = PersistenceController.getViewContext()
        self.isUploadInProgress = false
        self.isDownloadInProgress = false
        self.server = connection
        self.userState = userState
        self.userSettings = userSettings
        self.inSigOverlays = inSigOverlays
        self.envManager = envManager
    }

    public func quickSync(_ type: SyncDataType) async -> Bool {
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

    public func sendChangesToServer(_ type: SyncDataType) async -> InSigResult<SyncUploadResponse>? {
        let backgroundContext = PersistenceController.getNewBackgroundContext()

//        await MainActor.run {
        self.isUploadInProgress = true
//        }

        let response = await self.sendRecordChanges(backgroundContext: backgroundContext, type)

//        await MainActor.run {
        self.isUploadInProgress = false
//        }

        return response
    }

    public func requestUpdatesFromServer(_ type: SyncDataType) async -> InSigResult<SyncUploadRequest>? {
        let backgroundContext = PersistenceController.getNewBackgroundContext()
//        await MainActor.run {
        self.isDownloadInProgress = true
//        }

        let response = await self.downloadNewServerChanges(vc: backgroundContext, type)
//        await MainActor.run {
        self.isDownloadInProgress = false
//        }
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

        // Clear the server ID on the device token
        let device = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        device.serverDeviceId = nil
        device.lastSyncedAt = nil
        self.saveChanges(vc: vc)

        let device2 = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        print("new device data")
        print(String(describing: device2))

        // Delete all relevant records
        await self.deleteAllRecords(backgroundContext: vc)
    }

    public func deleteAllRecords(backgroundContext vc: NSManagedObjectContext) async {
        await vc.perform {
            CoreDataUtils.deleteEntity(using: RecipeRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: CategoryRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: SyncToken.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: AssetRecord.fetchRequest(), vc)
            self.saveChanges(vc: vc)
        }
    }
}

// MARK: Quick Sync (delta upload)

private extension SyncEngine {
    /// Registers the device with the server if needed. Then sends all syncable records that need to be sent
    ///
    /// Current record types synced with the server:
    /// - Asset records
    /// - Recipe records
    /// - Category records
    private func sendRecordChanges(backgroundContext vc: NSManagedObjectContext, _ type: SyncDataType) async -> InSigResult<SyncUploadResponse>? {
        // Make sure the device is registered with the server before we do anything
        guard await self.registerDevice(vc: vc) else { return .none }

        let syncPlan = await self.getSyncPlan(backgroundContext: vc, type)

        try? await withThrowingTaskGroup(of: (InSigError?).self) { group in
            // Sync all assets one-by-one
            for assetRecord in syncPlan.assetSet {
                let wasAdded = group.addTaskUnlessCancelled {
                    let error = await self.sendAssetRecord(vc: vc, assetToSend: assetRecord)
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

        // Create the sync packet for all other data
        let (syncPacket, syncActionCache) = self.createSyncPacket(vc: vc, syncPlan: syncPlan)

        // TODO: send to the server. Maybe the server should pass back a struct with info about that records where synced properly
        let result = await self.sendSyncPacket(packet: syncPacket)
        if let result = result {
            if case .failure(let inSigError) = result {
                print(inSigError)
                print((inSigError.call_stack ?? []).joined(separator: "\n"))
            }

            if case .success(let syncResponse) = result {
                await vc.perform {
                    self.parseSyncResponse(syncResponse: syncResponse.payload, syncActionCache: syncActionCache, vc: vc)
                }
            }
        }

        return result
    }

    private func getSyncPlan(backgroundContext vc: NSManagedObjectContext, _ type: SyncDataType) async -> SyncRequestPlan {
        var syncPlan = SyncRequestPlan()
        switch type {
        case .photos:
            await PhotosSyncer.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
        case .recipe:
            await RecipeSyncer.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
        case .all:
            await RecipeSyncer.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
        }

        return syncPlan
    }

    private func registerDevice(vc: NSManagedObjectContext) async -> Bool {
        await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            guard deviceState.serverDeviceId == nil else { return }

            // Create the packet
            guard let codedDeviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState) else { return }
            let jsonEncoder = ServerConnection.createEncoder()
            guard let jsonData = try? jsonEncoder.encode(codedDeviceState) else { return }

            Task {
                // Send to server
                let result: InSigResult<CR_DeviceSyncState> = await self.server.sendPostReq(.registerDevice, body: jsonData, isJsonData: true)

                // Parse response
                if case .failure(let inSigError) = result {
                    print(inSigError)
                    print((inSigError.call_stack ?? []).joined(separator: "\n"))
                    //                return false
                }

                if case .success(let syncResponse) = result {
                    await vc.perform {
                        // Update the device state based on what the server says
                        _ = syncResponse.payload.mergeToRecord(vc: vc, destRecord: deviceState)
                    }
                }
            }
        }
        return true
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private func sendAssetRecord(vc: NSManagedObjectContext, assetToSend: AssetRecord) async -> InSigError? {
        guard let syncToken = assetToSend.syncToken else { return nil }
        guard syncToken.isTokenOutOfDate() else { return nil }

        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        let cr_deviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState)
        let syncActionCache = SyncActionCache(deviceSyncState: deviceState)

        // If the asset was created before the device ID was created, then lets set the src device ID now
        if assetToSend.srcServerDeviceId == nil {
            assetToSend.srcServerDeviceId = deviceState.serverDeviceId
        }

        syncToken.syncStatus = .isSyncing

        // Create the packet
        guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetToSend) else { return nil }
        guard let imageData = assetToSend.loadAssetData() else { return nil }
        let assetSyncPacket = SyncAssetUploadRequest(deviceSyncState: cr_deviceState, asset: codedRecord)
        syncActionCache.addToCacheMap(syncableRecord: assetToSend)

        // Send to server
        let result: InSigResult<SyncUploadResponse> = await self.server.sendAssetRecord(assetPacket: assetSyncPacket, data: imageData)

        // Parse response
        if case .failure(let inSigError) = result {
            return inSigError
        }

        if case .success(let syncResponse) = result {
            await vc.perform {
                self.parseSyncResponse(syncResponse: syncResponse.payload, syncActionCache: syncActionCache, vc: vc)

                // Make sure we clean up any stale data if this token is no longer owned by the device
                if assetToSend.srcServerDeviceId != deviceState.serverDeviceId {
                    assetToSend.cleanUpClonedAssetData()
                    assetToSend.needsUpdateFromServer = true
                    assetToSend.isClonedAsset = true
                }
            }
        }

        return nil
    }

    /// Creates the packet to send, and creates a SyncActionCache that's necessary to process the server's response
    private func createSyncPacket(vc: NSManagedObjectContext, syncPlan: SyncRequestPlan) -> (SyncUploadRequest, SyncActionCache) {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        var syncPacket = SyncUploadRequest(deviceSyncState: CR_DeviceSyncState.toCodable(fromRecord: deviceState))
        let syncCache: SyncActionCache = .init(deviceSyncState: deviceState)

        // Sync all recipe objects that need syncing
        for recipeToSync in syncPlan.recipeSet {
            guard let syncToken = recipeToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            guard let codedRecord = CR_RecipeRecord.toCodable(fromRecord: recipeToSync) else { continue }

            syncToken.syncStatus = .isSyncing
            syncPacket.recipeDeltas.append(codedRecord)
            syncCache.addToCacheMap(syncableRecord: recipeToSync)
        }

        // Sync all category objects that need syncing
        for categoryToSync in syncPlan.categorySet {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            guard let codedRecord = CR_CategoryRecord.toCodable(fromRecord: categoryToSync) else { continue }

            syncToken.syncStatus = .isSyncing
            syncPacket.categoryDeltas.append(codedRecord)
            syncCache.addToCacheMap(syncableRecord: categoryToSync)
        }

        self.saveChanges(vc: vc)

        return (syncPacket, syncCache)
    }

    private func sendSyncPacket(packet: SyncUploadRequest) async -> InSigResult<SyncUploadResponse>? {
        do {
            let jsonEncoder = ServerConnection.createEncoder()
            let jsonData = try jsonEncoder.encode(packet)
            let result: InSigResult<SyncUploadResponse> = await server.sendPostReq(.sendSyncPacket, body: jsonData, isJsonData: true)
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

    /// Once we confirmed that a successful sync action happened, this function will parse the data returned by the server
    /// This is where we update all the sync tokens to match the server, and we clean up data that should be deleted
    private func parseSyncResponse(syncResponse: SyncUploadResponse, syncActionCache: SyncActionCache, vc: NSManagedObjectContext) {
        // Update the device state based on what the server says
        _ = syncResponse.deviceSyncState.mergeToRecord(vc: vc, destRecord: syncActionCache.deviceSyncState)

        // For each syncToken passed back in the response, merge the changes in:
        for serverToken in syncResponse.syncTokens {
            // Get the SyncableRecord to avoid an extra fetch if possible
            let record = syncActionCache.getRecordFromCache(tokenRefId: serverToken.id)
            self.updateSyncTokenAndMergeRecord(serverSyncToken: serverToken, record: record, vc: vc)
        }

        self.saveChanges(vc: vc)
    }

    private func updateSyncTokenAndMergeRecord(serverSyncToken: CR_SyncToken, record: SyncableRecord?, vc: NSManagedObjectContext) {
        // Get the SyncableRecord to avoid an extra fetch if possible
        let _updatedSyncToken = serverSyncToken.mergeToRecord(vc: vc, destRecord: record?.syncToken)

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
    private func downloadNewServerChanges(vc: NSManagedObjectContext, _ type: SyncDataType) async -> InSigResult<SyncUploadRequest>? {
        guard let deviceState = CR_DeviceSyncState.toCodable(fromRecord: DeviceSyncState.getOrCreateDeviceState(vc: vc)) else { return nil }

        let downloadRequest = SyncDownloadRequest(deviceSyncState: deviceState, dataType: type)
        guard let serverResponse = await self.sendDownloadRequest(using: downloadRequest) else { return nil }

        if case .failure(let inSigError) = serverResponse {
            print(inSigError)
            print()
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
        }

        if case .success(let inSigSuccess) = serverResponse {
            await self.mergeNewDeltas(using: inSigSuccess.payload, vc)
            let result = await self.downloadAssets(vc) // TODO: maybe there's a better way to do this than having to refetch all the assets again
            if let result { return .failure(result) }
        }

        return serverResponse
    }

    private func sendDownloadRequest(using request: SyncDownloadRequest) async -> InSigResult<SyncUploadRequest>? {
        do {
            let jsonData = try ServerConnection.createEncoder().encode(request)
            let result: InSigResult<SyncUploadRequest> = await server.sendPostReq(.getDeviceUpdates, body: jsonData, isJsonData: true)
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

    private func mergeNewDeltas(using response: SyncUploadRequest, _ vc: NSManagedObjectContext) async {
        await vc.perform {
            _ = response.deviceSyncState?.mergeToRecord(vc: vc, destRecord: nil)

            // Merge each category as necessary:
            for categoryToSave in response.categoryDeltas {
                _ = categoryToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            for assetToSave in response.assetDeltas {
                _ = assetToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            for recipeToSave in response.recipeDeltas {
                _ = recipeToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            self.saveChanges(vc: vc)
        }
    }

    /// Downloads the assets data to store on the device (ex: an image that was uploaded from a different device)
    /// - Parameter vc: managed object context for all core data stuff
    /// - Returns: The error if something bad happened. Returns `nil` if nothing went wrong
    private func downloadAssets(_ vc: NSManagedObjectContext) async -> InSigError? {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        let cr_deviceState = CR_DeviceSyncState.toCodable(fromRecord: deviceState)

        // Fetch all assets that we have that need to be updated from the server
        let staleAssets = await vc.perform {
            CoreDataUtils.wrappedFetchRequest(fetchRequest: AssetRecord.fetchAllStaleAssetsRequest(), vc: vc)
        }

        for assetToDownload in staleAssets {
            guard let syncToken = assetToDownload.syncToken else { continue }
            guard assetToDownload.srcServerDeviceId != deviceState.serverDeviceId else { continue }
            print("type: \(assetToDownload.assetDescriptor)")

            // Create the packet
            guard let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetToDownload) else { continue }
            let assetSyncPacket = SyncAssetUploadRequest(deviceSyncState: cr_deviceState, asset: codedRecord)

            // Send to server
            let result: InSigResultNoSuccessWrapper<Data> = await self.server.downloadAssetData(assetPacket: assetSyncPacket)

            // Parse response
            if case .failure(let inSigError) = result {
                print(inSigError)
                print()
                print((inSigError.call_stack ?? []).joined(separator: "\n"))
                return inSigError
            }

            if case .success(let assetData) = result {
                await vc.perform {
                    assetToDownload.onDownloadedDataFromServer(assetData: assetData)
                }
            }
        }

        return nil
    }
}

// MARK: Helper functions
extension SyncEngine {
    private func saveChanges(vc: NSManagedObjectContext) {
        do {
            try vc.save()
        } catch {
            _ = InSigError(
                title: "Failed to save the new sync tokens",
                msg: "We tried to merge the server sync tokens with client ones, but core data refused to save things",
                inner_err: String(describing: error.localizedDescription)
            )
        }
        print("finished saving")
        print("has changes: \(vc.hasChanges)")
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

// MARK: Nested SyncEngine types:
extension SyncEngine {
    public struct SyncRequestPlan {
        var recipeSet: Set<RecipeRecord> = []
        var categorySet: Set<CategoryRecord> = []
        var assetSet: Set<AssetRecord> = []
    }

    /// Represents what the server expects to receive when we want to sync records
    public struct SyncUploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var recipeDeltas: [CR_RecipeRecord] = []
        var categoryDeltas: [CR_CategoryRecord] = []
        var assetDeltas: [CR_AssetRecord] = []
    }

    /// Represents the server response after a successful sync happens
    public struct SyncUploadResponse: Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var syncTokens: [CR_SyncToken]
    }

    /// Used when sending an receiving synced assets
    public struct SyncAssetUploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var asset: CR_AssetRecord
    }

    public struct SyncDownloadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var dataType: SyncDataType
    }
}

extension SyncEngine {
    public enum SyncDataType: String, Encodable, Decodable {
        case photos
        case recipe
        case all
    }
}
