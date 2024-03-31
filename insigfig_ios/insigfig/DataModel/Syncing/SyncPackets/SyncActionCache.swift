//
//  SyncPacketCache.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/20/23.
//

import CoreData
import Foundation

public class SyncPacketCache {
    public let deviceStateObjectId: NSManagedObjectID
    private var tokenIdMap: [UUID: NSManagedObjectID] = [:]
    private var transientIdMap: [String: NSManagedObjectID] = [:]

    init(deviceStateObjectId: NSManagedObjectID) {
        self.deviceStateObjectId = deviceStateObjectId
        self.tokenIdMap = [:]
        self.transientIdMap = [:]
    }

    func addToCacheMap(syncableRecord: SyncableRecord) {
        guard let syncToken = syncableRecord.syncToken else { return }

        // If there's a tokenId (which comes from the server), use that as the ID to cache
        if let tokenId = syncToken.tokenId {
            self.tokenIdMap[tokenId] = syncableRecord.objectID
        }

        // Always add the record to the transientID map since we don't know if the server might want to change the tokenId
        if let transientId = syncToken.transientId {
            self.transientIdMap[transientId] = syncableRecord.objectID
        }
    }

    func getRecordFromCache(_ vc: NSManagedObjectContext, tokenRefId: SyncTokenRef) -> SyncableRecord? {
        // If there's a token ID and the tokenId was previously cached, return that.
        if let tokenId = tokenRefId.tokenId,
           let objectIdFound = self.tokenIdMap[tokenId]
        {
            return CoreDataUtils.loadRecord(vc, using: objectIdFound)
        }

        // Otherwise, use the transient ID to get the cached record
        if let transientId = tokenRefId.transientId,
           let objectIdFound = self.transientIdMap[transientId]
        {
            return CoreDataUtils.loadRecord(vc, using: objectIdFound)
        }

        fatalError("We should never reach here")
//        return nil
    }
}
