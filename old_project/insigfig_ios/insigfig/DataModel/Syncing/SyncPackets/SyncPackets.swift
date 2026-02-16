//
//  SyncPackets.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/31/24.
//

import CoreData
import Foundation

public enum SyncPackets {}

public extension SyncPackets {
    /// Represents what the server expects to receive when we want to sync records
    struct UploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var recipeDeltas: [CR_RecipeRecord] = []
        var categoryDeltas: [CR_CategoryRecord] = []
        var moneyTrxDeltas: [CR_MoneyTransactionRecord] = []
        var assetDeltas: [CR_AssetRecord] = []

        public func totalRecordCount() -> Int {
            return self.recipeDeltas.count + self.categoryDeltas.count + self.assetDeltas.count + self.moneyTrxDeltas.count
        }
    }

    /// Represents the server response after a successful sync happens
    struct UploadResponse: Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var syncTokens: [CR_SyncToken]
    }

    /// Used when sending an receiving synced assets
    struct AssetUploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var asset: CR_AssetRecord

        // Used when downloading an asset to fetch the CoreData asset when needed
        @CodableIgnored
        var assetRecordObjectId: NSManagedObjectID?

        // Used when downloading an asset to store the file path we need to stream all the data into
        @CodableIgnored
        var assetDestinationFileURL: URL?
    }

    /// Used when sending an receiving synced assets
    internal typealias AssetDownloadRequest = AssetUploadRequest

    struct DownloadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var dataType: SyncPlan.SyncDataType
    }

    internal typealias DownloadResponse = UploadRequest
}

public extension SyncPackets.UploadRequest {
    static func create(_ vc: NSManagedObjectContext, plan syncPlan: SyncPlan) async -> (SyncPackets.UploadRequest, SyncPacketCache) {
        return await vc.perform {
            let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)
            var syncPacket = SyncPackets.UploadRequest(deviceSyncState: CR_DeviceSyncState.toCodable(fromRecord: deviceState))
            let syncCache = SyncPacketCache(deviceStateObjectId: deviceState.objectID)

            // Sync all recipe objects that need syncing
            for recipeObjectID in syncPlan.recipeSet {
                guard let recipeToSync: RecipeRecord = CoreDataUtils.loadRecord(vc, using: recipeObjectID) else { continue }
                guard let syncToken = recipeToSync.syncToken else { continue }
                guard syncToken.isTokenOutOfDate() else { continue }
                guard let codedRecord = CR_RecipeRecord.toCodable(fromRecord: recipeToSync) else { continue }

                syncToken.syncStatus = .isSyncing
                syncPacket.recipeDeltas.append(codedRecord)
                syncCache.addToCacheMap(syncableRecord: recipeToSync)
            }

            // Sync all category objects that need syncing
            for categoryObjectID in syncPlan.categorySet {
                guard let categoryToSync: CategoryRecord = CoreDataUtils.loadRecord(vc, using: categoryObjectID) else { continue }
                guard let syncToken = categoryToSync.syncToken else { continue }
                guard syncToken.isTokenOutOfDate() else { continue }
                guard let codedRecord = CR_CategoryRecord.toCodable(fromRecord: categoryToSync) else { continue }

                syncToken.syncStatus = .isSyncing
                syncPacket.categoryDeltas.append(codedRecord)
                syncCache.addToCacheMap(syncableRecord: categoryToSync)
            }

            // Sync all money transaction objects that need syncing
            for trxObjectID in syncPlan.moneyTrxSet {
                guard let moneyTrxToSync: MoneyTransactionRecord = CoreDataUtils.loadRecord(vc, using: trxObjectID) else { continue }
                guard let syncToken = moneyTrxToSync.syncToken else { continue }
                guard syncToken.isTokenOutOfDate() else { continue }
                guard let codedRecord = CR_MoneyTransactionRecord.toCodable(fromRecord: moneyTrxToSync) else { continue }

                syncToken.syncStatus = .isSyncing
                syncPacket.moneyTrxDeltas.append(codedRecord)
                syncCache.addToCacheMap(syncableRecord: moneyTrxToSync)
            }

            CoreDataUtils.safeSaveChanges(vc)

            return (syncPacket, syncCache)
        }
    }
}
