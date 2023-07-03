//
//  SyncActions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import CoreData
import Foundation

/// A class handling all syncing logic
class SyncActions {
    private static func saveChanges(vc: NSManagedObjectContext) {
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

// MARK: Quick Sync (delta upload)
extension SyncActions {
    /// Represents what the server expects to receive when we want to sync records
    public struct SyncDeltasPacket: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var recipeDeltas: [CR_RecipeRecord] = []
        var categoryDeltas: [CR_CategoryRecord] = []
    }

    /// Used to sync all records:
    ///     - Recipe records
    ///     - Category records
    static func quickSyncRecordDeltas(backgroundContext vc: NSManagedObjectContext) async -> InSigResult<SyncPacketResponse>? {
        // Create the sync packet
        let (syncPacket, syncActionCache) = await vc.perform {
            SyncActions.createSyncPacket(vc: vc)
        }

        // TODO: send to the server. Maybe the server should pass back a struct with info about that records where synced properly
        let result = await SyncActions.sendSyncPacket(packet: syncPacket)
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
            print()
        }

        return result
    }

    /// Creates the packet to send, and creates a SyncActionCache that's necessary to process the server's response
    public static func createSyncPacket(vc: NSManagedObjectContext) -> (SyncDeltasPacket, SyncActionCache) {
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

    private static func sendSyncPacket(packet: SyncDeltasPacket) async -> InSigResult<SyncPacketResponse>? {
        do {
            let jsonEncoder = Server.encoder
            let jsonData = try jsonEncoder.encode(packet)
            let result: InSigResult<SyncPacketResponse> = await Server.sendPostReq(.sendSyncPacket, body: jsonData, isJsonData: true)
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
    private static func parseSyncResponse(syncResponse: SyncPacketResponse, syncActionCache: SyncActionCache, vc: NSManagedObjectContext) {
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

        Self.saveChanges(vc: vc)
    }
}

// MARK: Download updates

extension SyncActions {
    static func downloadNewServerChanges(vc: NSManagedObjectContext) async -> InSigResult<SyncDeltasPacket>? {
        guard let deviceState = CR_DeviceSyncState.toCodable(fromRecord: DeviceSyncState.getOrCreateDeviceState(vc: vc)) else { return nil }
        guard let serverResponse = await SyncActions.sendDownloadRequest(withState: deviceState) else { return nil }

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
            await SyncActions.mergeNewDeltas(using: inSigSuccess.payload, vc)
        }
        print()

        return serverResponse
    }

    private static func sendDownloadRequest(withState state: CR_DeviceSyncState) async -> InSigResult<SyncDeltasPacket>? {
        do {
            let jsonData = try Server.encoder.encode(state)
            let result: InSigResult<SyncDeltasPacket> = await Server.sendPostReq(.getDeviceUpdates, body: jsonData, isJsonData: true)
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

    private static func mergeNewDeltas(using response: SyncDeltasPacket, _ vc: NSManagedObjectContext) async {
        await vc.perform {
            // Merge each category as necessary:
            response.categoryDeltas.forEach { categoryToSave in
                _ = categoryToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            response.recipeDeltas.forEach { recipeToSave in
                _ = recipeToSave.mergeToRecord(vc: vc, destRecord: nil)
            }

            SyncActions.saveChanges(vc: vc)
        }
    }
}

extension SyncActions {
    /// If we expect the app to switch to a different environment, then this function should be run to make sure things get saved
    ///  off to the server we're switching away from
    ///  - Returns true if we successfully saved off all the data to the active server (before the switch), false if an error occurred
    public static func PrepareDataForEnvironmentSwitch(backgroundContext vc: NSManagedObjectContext) async throws {
//        throw EnvironmentManagerError.invalidEnvironmentID // test code to show the failure message when something wrong happens here.

        let response = await SyncActions.quickSyncRecordDeltas(backgroundContext: vc)

        if case .failure = response {
            throw EnvironmentManagerError.invalidEnvironmentID
        }

        // Clear the server ID on the device token
        let device = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        device.serverDeviceId = nil
        device.lastSyncedAt = nil

        // Delete all relevant records
        await vc.perform {
            CoreDataUtils.deleteEntity(using: RecipeRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: CategoryRecord.fetchRequest(), vc)
            CoreDataUtils.deleteEntity(using: SyncToken.fetchRequest(), vc)
            SyncActions.saveChanges(vc: vc)
        }
    }
}

/// Represents the server response after a successful sync happens
struct SyncPacketResponse: Decodable {
    var deviceSyncState: CR_DeviceSyncState
    var syncTokens: [CR_SyncToken]
}
