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
    /// Used to sync all records:
    ///     - Recipe records
    static func syncAllRecords(vc: NSManagedObjectContext) async -> InSigResult<SyncPacketResponse>? {
        // Create the sync packet
        let (syncPacket, syncActionCache) = SyncActions.createSyncPacket(vc: vc)

        // TODO: send to the server. Maybe the server should pass back a struct with info about that records where synced properly
        let result = await SyncActions.sendSyncPacket(packet: syncPacket)
        if let result = result {
            if case .failure(let inSigError) = result {
                print(inSigError)
                print()
                print((inSigError.call_stack ?? []).joined(separator: "\n"))
            }

            if case .success(let syncResponse) = result {
                await self.parseSyncResponse(syncResponse: syncResponse.payload, syncActionCache: syncActionCache, vc: vc)
            }
            print()
        }

        return result
    }

    /// Creates the packet to send, and creates a SyncActionCache that's necessary to process the server's response
    public static func createSyncPacket(vc: NSManagedObjectContext) -> (SyncPacket, SyncActionCache) {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
        var syncPacket = SyncPacket(deviceSyncState: deviceState)
        var syncCache: SyncActionCache = .init(deviceSyncState: deviceState)

        // Sync all recipe objects that need syncing
        let allRecipes = SyncActions.wrappedFetchRequest(fetchRequest: RecipeRecord.fetchRequest(), vc: vc)
        for recipeToSync in allRecipes {
            guard let syncToken = recipeToSync.syncToken else { continue }
            guard let clientId = syncToken.clientId else { continue }
            guard SyncActions.isRecordOutOfSync(token: syncToken) else { continue }

            syncPacket.recipeDeltas.append(recipeToSync)
            syncCache.syncableRecordsMap[clientId] = recipeToSync
        }

        // Sync all category objects that need syncing
        let allCategories = SyncActions.wrappedFetchRequest(fetchRequest: CategoryRecord.fetchRequest(), vc: vc)
        for categoryToSync in allCategories {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard let clientId = syncToken.clientId else { continue }
            guard SyncActions.isRecordOutOfSync(token: syncToken) else { continue }

            syncPacket.categoryDeltas.append(categoryToSync)
            syncCache.syncableRecordsMap[clientId] = categoryToSync
        }

        print(syncCache)
        return (syncPacket, syncCache)
    }

    private static func sendSyncPacket(packet: SyncPacket) async -> InSigResult<SyncPacketResponse>? {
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
    private static func parseSyncResponse(syncResponse: SyncPacketResponse, syncActionCache: SyncActionCache, vc: NSManagedObjectContext) async {
        // Update the device state based on what the server says
        syncActionCache.deviceSyncState.updateFromServerDeviceState(serverDeviceStatus: syncResponse.deviceSyncState)

        // TODO: Have the server search for all records that the device is not aware of, and to send them to the device
        // The device should then create new entities based on the data received

        // For each syncToken passed back in the response, merge the changes in:
        for serverToken in syncResponse.syncTokens {
            // Get the SyncableRecord
            guard let record = syncActionCache.syncableRecordsMap[serverToken.clientId] else { _ = InSigError(title: "Client ID mismatch during sync", msg: "We got a sync token from the server, but the clientId returned by the sync token did not match one of the ones sent in this sync action.", inner_err: "The faulty sync token we got: \(String(describing: serverToken))"); continue }
            record.syncToken?.mergeServerToken(serverToken: serverToken)

            // If the record was marked for hardDeletion, and the server accepted it (we know the server accepted the
            // hard deletion because the sync token returned by the server has a hard deleted timestamp), then we
            // should actually finish off hard deleting the record from here
            if record.syncToken?.hardDeletedAt != nil {
                vc.delete(record)
            }
        }

        await Self.saveChanges(vc: vc)
    }

    private static func saveChanges(vc: NSManagedObjectContext) async {
        await MainActor.run {
            do {
                try vc.save()
            } catch {
                _ = InSigError(
                    title: "Failed to save the new sync tokens",
                    msg: "We tried to merge the server sync tokens with client ones, but core data refused to save things",
                    inner_err: String(describing: error.localizedDescription)
                )
            }
        }
    }

    private static func wrappedFetchRequest<T: NSManagedObject>(fetchRequest: NSFetchRequest<T>, vc: NSManagedObjectContext) -> [T] {
        do {
            // Perform Fetch Request
            let allObjects = try vc.fetch(fetchRequest)
            return allObjects
        } catch {
            _ = InSigError(
                title: "Unable to fetch an entity from CoreData",
                msg: "We tried to fetch some records in SyncActions.wrappedFetchRequest (probably during a sync), but for some reason failed",
                inner_err: String(describing: error),
                context: vc
            )
        }
        return []
    }

    /// This function should be used to determine if a record needs to be sent to the server
    public static func isRecordOutOfSync(token: SyncToken) -> Bool {
        // If there is no serverId attached, assume it's never been synced
        if token.serverId == nil {
            return true
        }

        // Check if the status was set to .hasChanges
//        if token.syncStatus == .hasChanges {
//            return true
//        }

        // Check if the last updated at time was after the last synced time
        if let lastUpdatedAt = token.lastUpdatedAt, let lastSyncedAt = token.lastSyncedAt {
            return lastUpdatedAt > lastSyncedAt
        }

        return false
    }
}

/// Represents what the server expects to receive when we want to sync records
public struct SyncPacket: Encodable {
    var deviceSyncState: DeviceSyncState
    var recipeDeltas: [RecipeRecord] = []
    var categoryDeltas: [CategoryRecord] = []
}

/// Represents the server response after a successful sync happens
struct SyncPacketResponse: Decodable {
    var deviceSyncState: ServerDeviceSyncState
    var syncTokens: [ServerSyncToken]
}

struct SyncActionCache {
    typealias SyncableRecordsMap = [UUID: SyncableRecord]

    var deviceSyncState: DeviceSyncState
    var syncableRecordsMap: SyncableRecordsMap = [:]
}

/// Represents a decodable version of sync token (so that we don't need to deal with CoreData and handling merging just yet
struct ServerSyncToken: Decodable {
    var serverId: UUID?
    var syncStatus: String
    var clientId: UUID
    var createdAt: Date
    var softDeletedAt: Date?
    var hardDeletedAt: Date?
    var lastSyncedAt: Date?
    var lastUpdatedAt: Date?
}

/// Represents a device sync state response that we'd receive from the server
public struct ServerDeviceSyncState: Decodable {
    var clientDeviceId: UUID
    var serverDeviceId: UUID
    var lastSyncedAt: Date?
}
