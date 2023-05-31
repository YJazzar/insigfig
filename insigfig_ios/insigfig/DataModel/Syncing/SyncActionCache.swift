//
//  SyncActionCache.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/20/23.
//

import Foundation

class SyncActionCache {
    public var deviceSyncState: DeviceSyncState
    private var tokenIdMap: [UUID: SyncableRecord] = [:]
    private var transientIdMap: [String: SyncableRecord] = [:]

    init(deviceSyncState: DeviceSyncState) {
        self.deviceSyncState = deviceSyncState
        self.tokenIdMap = [:]
        self.transientIdMap = [:]
    }

    func addToCacheMap(syncableRecord: SyncableRecord) {
        guard let syncToken = syncableRecord.syncToken else { return }

        // If there's a tokenId (which comes from the server), use that as the ID to cache
        if let tokenId = syncToken.tokenId {
            self.tokenIdMap[tokenId] = syncableRecord
        }

        // Always add the record to the transientID map since we don't know if the server might want to change the tokenId
        if let transientId = syncToken.transientId {
            self.transientIdMap[transientId] = syncableRecord
        }
    }

    func getRecordFromCache(tokenRefId: SyncTokenRef) -> SyncableRecord? {
        // If there's a token ID and the tokenId was previously cached, return that.
        if let tokenId = tokenRefId.tokenId,
           let recordFound = self.tokenIdMap[tokenId]
        {
            return recordFound
        }

        // Otherwise, use the transient ID to get the cached record
        if let transientId = tokenRefId.transientId,
           let recordFound = self.transientIdMap[transientId]
        {
            return recordFound
        }

        fatalError("We should never reach here")
//        return nil
    }
}
