//
//  SyncContextInfo.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//

import Combine
import CoreData
import Foundation
import SwiftUI

class SyncContext: ObservableObject {
    public var mainObjectContext: NSManagedObjectContext

    @Published private(set) var isUploadInProgress: Bool
    @Published private(set) var isDownloadInProgress: Bool

    let server: ServerConnection
    let userState: UserInfo
    let userSettings: UserSettings
    let inSigAlerts: InSigAlerts
    let envManager: EnvironmentManager

    var subscriptions = Set<AnyCancellable>()

    init(connection: ServerConnection, userState: UserInfo, userSettings: UserSettings, inSigAlerts: InSigAlerts, envManager: EnvironmentManager) {
        self.mainObjectContext = PersistenceController.getViewContext()
        self.isUploadInProgress = false
        self.isDownloadInProgress = false
        self.server = connection
        self.userState = userState
        self.userSettings = userSettings
        self.inSigAlerts = inSigAlerts
        self.envManager = envManager

        self.userSettings.$serverEnvId.sink { newValue in
            self.trySwitchEnvironment(oldServerId: self.envManager.activeEnvironmentId, newServerId: newValue)
        }.store(in: &self.subscriptions)
    }

    public func sendChangesToServer(onComplete: @escaping (InSigResult<SyncPacketResponse>?) -> Void) {
        let backgroundContext = PersistenceController.getNewBackgroundContext()
        self.isUploadInProgress = true

        Task {
            let response = await self.quickSyncRecordChanges(backgroundContext: backgroundContext)

            await MainActor.run {
                self.isUploadInProgress = false
                onComplete(response)
            }
        }
    }

    public func requestUpdatesFromServer(onComplete: @escaping (InSigResult<SyncDeltasPacket>?) -> Void) {
        let backgroundContext = PersistenceController.getNewBackgroundContext()
        self.isDownloadInProgress = true

        Task {
            let response = await self.downloadNewServerChanges(vc: backgroundContext)
            await MainActor.run {
                self.isDownloadInProgress = false
                onComplete(response)
            }
        }
    }

    /// If we expect the app to switch to a different environment, then this function should be run to make sure things get saved
    ///  off to the server we're switching away from
    ///  - Returns true if we successfully saved off all the data to the active server (before the switch), false if an error occurred
    public func prepareDataForEnvironmentSwitch(backgroundContext vc: NSManagedObjectContext) async throws {
//        throw EnvironmentManagerError.invalidEnvironmentID // test code to show the failure message when something wrong happens here.

        let response = await self.quickSyncRecordChanges(backgroundContext: vc)

        if case .failure = response {
            throw EnvironmentManagerError.invalidEnvironmentID
        }

        // Clear the server ID on the device token
        let device = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        device.serverDeviceId = nil
        device.lastSyncedAt = nil

        // Delete all relevant records
        await self.deleteAllRecords(backgroundContext: vc)
    }

    public func deleteAllRecords(backgroundContext vc: NSManagedObjectContext) async {
        await vc.perform {
            CoreDataUtils.deleteEntity(using: RecipeRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: CategoryRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: SyncToken.fetchRequest(), vc)
            self.saveChanges(vc: vc)
        }
    }
}

// MARK: Quick Sync (delta upload)

private extension SyncContext {
    /// Used to sync all records:
    ///     - Recipe records
    ///     - Category records
    private func quickSyncRecordChanges(backgroundContext vc: NSManagedObjectContext) async -> InSigResult<SyncPacketResponse>? {
        // Create the sync packet
        let (syncPacket, syncActionCache) = await vc.perform {
            self.createSyncPacket(vc: vc)
        }

        // TODO: send to the server. Maybe the server should pass back a struct with info about that records where synced properly
        let result = await self.sendSyncPacket(packet: syncPacket)
        if let result = result {
            if case .failure(let inSigError) = result {
                print(inSigError)
                print()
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

    /// Creates the packet to send, and creates a SyncActionCache that's necessary to process the server's response
    func createSyncPacket(vc: NSManagedObjectContext) -> (SyncDeltasPacket, SyncActionCache) {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        var syncPacket = SyncDeltasPacket(deviceSyncState: CR_DeviceSyncState.toCodable(fromRecord: deviceState))
        var syncCache: SyncActionCache = .init(deviceSyncState: deviceState)

        // Sync all recipe objects that need syncing
        let allRecipes = CoreDataUtils.wrappedFetchRequest(fetchRequest: RecipeRecord.fetchRequest(), vc: vc)
        for recipeToSync in allRecipes {
            guard let syncToken = recipeToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }

            guard let codedRecord = CR_RecipeRecord.toCodable(fromRecord: recipeToSync) else { continue }
            syncPacket.recipeDeltas.append(codedRecord)
            syncCache.addToCacheMap(syncableRecord: recipeToSync)
        }

        // Sync all category objects that need syncing
        let allCategories = CoreDataUtils.wrappedFetchRequest(fetchRequest: CategoryRecord.fetchRequest(), vc: vc)
        for categoryToSync in allCategories {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }

            guard let codedRecord = CR_CategoryRecord.toCodable(fromRecord: categoryToSync) else { continue }
            syncPacket.categoryDeltas.append(codedRecord)
            syncCache.addToCacheMap(syncableRecord: categoryToSync)
        }

        //        print(syncCache)
        return (syncPacket, syncCache)
    }

    private func sendSyncPacket(packet: SyncDeltasPacket) async -> InSigResult<SyncPacketResponse>? {
        do {
            let jsonEncoder = ServerConnection.createEncoder()
            let jsonData = try jsonEncoder.encode(packet)
            let result: InSigResult<SyncPacketResponse> = await server.sendPostReq(.sendSyncPacket, body: jsonData, isJsonData: true)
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
    private func parseSyncResponse(syncResponse: SyncPacketResponse, syncActionCache: SyncActionCache, vc: NSManagedObjectContext) {
        // Update the device state based on what the server says
        _ = syncResponse.deviceSyncState.mergeToRecord(vc: vc, destRecord: syncActionCache.deviceSyncState)

        // TODO: Have the server search for all records that the device is not aware of, and to send them to the device
        // The device should then create new entities based on the data received

        // For each syncToken passed back in the response, merge the changes in:
        for serverToken in syncResponse.syncTokens {
            // Get the SyncableRecord to avoid an extra fetch if possible
            let record = syncActionCache.getRecordFromCache(tokenRefId: serverToken.id)
            let syncedToken = serverToken.mergeToRecord(vc: vc, destRecord: record?.syncToken)

            // If the record was marked for hardDeletion, and the server accepted it (we know the server accepted the
            // hard deletion because the sync token returned by the server has a hard deleted timestamp), then we
            // should actually finish off hard deleting the record from here
            if let record, record.syncToken?.hardDeletedAt != nil {
                vc.delete(record)
            }
        }

        self.saveChanges(vc: vc)
    }
}

// MARK: Download updates

private extension SyncContext {
    private func downloadNewServerChanges(vc: NSManagedObjectContext) async -> InSigResult<SyncDeltasPacket>? {
        guard let deviceState = CR_DeviceSyncState.toCodable(fromRecord: DeviceSyncState.getOrCreateDeviceState(vc: vc)) else { return nil }
        guard let serverResponse = await self.sendDownloadRequest(withState: deviceState) else { return nil }

//        switch serverResponse {
//        case .failure(let inSigError):
//        case .success(s)
//        }

        if case .failure(let inSigError) = serverResponse {
            print(inSigError)
            print()
            print((inSigError.call_stack ?? []).joined(separator: "\n"))
        }

        if case .success(let inSigSuccess) = serverResponse {
            await self.mergeNewDeltas(using: inSigSuccess.payload, vc)
        }

        return serverResponse
    }

    private func sendDownloadRequest(withState state: CR_DeviceSyncState) async -> InSigResult<SyncDeltasPacket>? {
        do {
            let jsonData = try ServerConnection.createEncoder().encode(state)
            let result: InSigResult<SyncDeltasPacket> = await server.sendPostReq(.getDeviceUpdates, body: jsonData, isJsonData: true)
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

    private func mergeNewDeltas(using response: SyncDeltasPacket, _ vc: NSManagedObjectContext) async {
        await vc.perform {
            // Merge each category as necessary:
            response.categoryDeltas.forEach { categoryToSave in
                _ = categoryToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            response.recipeDeltas.forEach { recipeToSave in
                _ = recipeToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            self.saveChanges(vc: vc)
        }
    }
}

/// Represents the server response after a successful sync happens
struct SyncPacketResponse: Decodable {
    var deviceSyncState: CR_DeviceSyncState
    var syncTokens: [CR_SyncToken]
}

// MARK: Helper functions
extension SyncContext {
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

// MARK: Nested SyncContext types:
extension SyncContext {
    /// Represents what the server expects to receive when we want to sync records
    struct SyncDeltasPacket: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var recipeDeltas: [CR_RecipeRecord] = []
        var categoryDeltas: [CR_CategoryRecord] = []
    }
}

// MARK: Env Switching logic
extension SyncContext {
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
        let context = PersistenceController.getNewBackgroundContext()
        Task {
            self.animateIsSwitchingEnvInProgress(isVisible: true)
            do {
                // Sync all changes to the server
                try await self.prepareDataForEnvironmentSwitch(backgroundContext: context)

                // For the active environment, make sure we actually change the environment reference in its respective manager
                try self.envManager.switchToEnvironment(usingId: newServerId)
            } catch {
                // If we failed to make the switch, then just revert back the switch
                self.revertServerUserDefaultAndShowFailure()
                _ = InSigError(
                    title: "Couldn't switch from the environment ID [\(oldServerId)] to the ID [\(newServerId)]",
                    msg: "It's possible that the pre-switch sync failed, or we were trying to switch to a non-valid server ID. Check what exception was thrown",
                    inner_err: String(describing: error)
                )
            }
            self.animateIsSwitchingEnvInProgress(isVisible: false)
        }
    }

    private func revertServerUserDefaultAndShowFailure() {
        Task { @MainActor in
            withAnimation {
                userSettings.serverEnvId = self.envManager.activeEnvironmentId
//                inSigAlerts.failedToSwitchServerShowing.isVisible = true
            }
        }
    }

    private func animateIsSwitchingEnvInProgress(isVisible newValue: Bool) {
        Task { @MainActor in
            withAnimation { inSigAlerts.isSwitchingEnvironmentInProgress.isVisible = newValue }
        }
    }

    private func askOfflineEnvironmentSwitch(_ oldServerId: Int, _ newServerId: Int) {
        // Before we show the alert, set up the subscriber to handle the user's action
        self.inSigAlerts.forceSwitchEnvironment.resetAndSubscribe { returnValue in
            if returnValue == .continueAction {
                self.continueOfflineEnvironmentSwitch(oldServerId, newServerId)
            } else {
                self.revertServerUserDefaultAndShowFailure()
            }
        }

        // Show the popup
        self.inSigAlerts.forceSwitchEnvironment.isVisible = false
        self.inSigAlerts.forceSwitchEnvironment.isVisible = true
    }

    private func continueOfflineEnvironmentSwitch(_ oldServerId: Int, _ newServerId: Int) {
        let context = PersistenceController.getNewBackgroundContext()
        Task {
            self.animateIsSwitchingEnvInProgress(isVisible: true)
            await self.deleteAllRecords(backgroundContext: context)
            try self.envManager.switchToEnvironment(usingId: newServerId)
            self.animateIsSwitchingEnvInProgress(isVisible: false)
        }
    }
}
