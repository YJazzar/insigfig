//
//  CR_SyncToken.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/28/23.
//

import CoreData
import Foundation

struct CR_SyncToken: CodableRecordProtocol {
    typealias DestRecord = SyncToken

    var id: SyncTokenRef
    var syncStatus: SyncStatus
    var lastUpdatedAt: Date?
    var lastSyncedAt: Date?
    var softDeletedAt: Date?
    var hardDeletedAt: Date?
    var createdAt: Date?

    /// Fetches and merges an existing sync token matching the current struct, or creates a new one
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> SyncToken {
        let destRecord: SyncToken? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let token = destRecord ?? CoreDataUtils.fetchSyncTokenOrCreateNew(vc, usingRef: self.id)

        // Make sure that if there's a transient ID attached to the codable object, that it matches the record we're merging into
        // We check against nil to make sure new SyncToken records are exempt from this check
        if let transientIdFromCodable = self.id.transientId {
            precondition(token.transientId == transientIdFromCodable)
        }

        token.tokenId = self.id.tokenId
        token.createdAt = self.createdAt
        token.softDeletedAt = self.softDeletedAt
        token.hardDeletedAt = self.hardDeletedAt
        token.lastSyncedAt = self.lastSyncedAt
        token.lastUpdatedAt = self.lastUpdatedAt
        token.syncStatus = self.syncStatus
        token.changedProps = []
        return token
    }

    static func toCodable(fromRecord: SyncToken?) -> CR_SyncToken? {
        guard let fromRecord else { return nil }

        return CR_SyncToken(id: fromRecord.tokenRef,
                            syncStatus: fromRecord.syncStatus,
                            lastUpdatedAt: fromRecord.lastUpdatedAt,
                            lastSyncedAt: fromRecord.lastSyncedAt,
                            softDeletedAt: fromRecord.softDeletedAt,
                            hardDeletedAt: fromRecord.hardDeletedAt,
                            createdAt: fromRecord.createdAt)
    }
}
