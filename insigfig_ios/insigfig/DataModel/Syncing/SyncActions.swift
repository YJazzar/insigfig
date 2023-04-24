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
    static func syncAllRecords(vc: NSManagedObjectContext) async {
        // Create the sync packet
        let syncPacket = SyncActions.createSyncPacket(vc: vc)

        // TODO: send to the server. Maybe the server should pass back a struct with info about that records where synced properly
        if let result = await SyncActions.sendSyncPacket(packet: syncPacket) {
            if case .failure(let inSigError) = result {
                print(inSigError)
                print()
                print((inSigError.call_stack ?? []).joined(separator: "\n"))
            }

            print()
        }

        for recipe in syncPacket.recipeDeltas {
            recipe.syncToken?.recordFinishedSyncing()
        }
        for category in syncPacket.categoryDeltas {
            category.syncToken?.recordFinishedSyncing()
        }
    }

    private static func sendSyncPacket(packet: SyncPacket) async -> InSigResult? {
        do {
            let jsonEncoder = Server.encoder
            let jsonData = try jsonEncoder.encode(packet)
            let result = await Server.sendPostReq(.sendSyncPacket, body: jsonData, isJsonData: true)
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

    public static func createSyncPacket(vc: NSManagedObjectContext) -> SyncPacket {
        var syncPacket = SyncPacket()

        // Sync all recipe objects that need syncing
        let allRecipes = SyncActions.wrappedFetchRequest(fetchRequest: RecipeRecord.fetchRequest(), vc: vc)
        for recipeToSync in allRecipes {
            guard let syncToken = recipeToSync.syncToken else { continue }
            guard SyncActions.isRecordOutOfSync(token: syncToken) else { continue }

            syncPacket.recipeDeltas.append(recipeToSync)
        }

        // Sync all category objects that need syncing
        let allCategories = SyncActions.wrappedFetchRequest(fetchRequest: CategoryRecord.fetchRequest(), vc: vc)
        for categoryToSync in allCategories {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard SyncActions.isRecordOutOfSync(token: syncToken) else { continue }

            syncPacket.categoryDeltas.append(categoryToSync)
        }
        return syncPacket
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
        if token.syncStatus == .hasChanges {
            return true
        }

        // Check if the last updated at time was after the last synced time
        if let lastUpdatedAt = token.lastUpdatedAt, let lastSyncedAt = token.lastSyncedAt {
            return lastUpdatedAt > lastSyncedAt
        }

        return false
    }
}

/// Represents what the server expects to receive when we want to sync records
public struct SyncPacket: Encodable {
    var recipeDeltas: [RecipeRecord] = []
    var categoryDeltas: [CategoryRecord] = []
}
