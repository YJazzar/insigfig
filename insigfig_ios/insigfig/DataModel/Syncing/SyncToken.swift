//
//  SyncRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/3/23.
//

import CoreData
import Foundation

/// A class stored in our Core Data models that will indicate whether a record was synced with the server or not
@objc(SyncToken)
public class SyncToken: NSManagedObject {
    // MARK: SyncToken helper (computed) properties

    // converts the raw string to and from the actual enum (raw value is stored in self.SyncStatus_raw)
    var syncStatus: SyncStatus {
        get {
            self.willAccessValue(forKey: "syncStatus_raw")
            let level = self.primitiveValue(forKey: "syncStatus_raw") as! String?
            self.didAccessValue(forKey: "syncStatus_raw")
            return SyncStatus(rawValue: level ?? "") ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "syncStatus_raw")
            self.setPrimitiveValue(primitiveValue, forKey: "syncStatus_raw")
            self.didChangeValue(forKey: "syncStatus_raw")
        }
    }

    /// Computed property to determine if the object has been soft-deleted or not
    var isSoftDeleted: Bool {
        return self.softDeletedAt != nil
    }

    // MARK: SyncToken helper functions
    func softDelete() {
        self.setPrimitiveValue(Date.now, forKey: "softDeletedAt")
        self.setPrimitiveValue(Date.now, forKey: "lastUpdatedAt")
        self.silentUpdateSyncStatus(.hasChanges)
    }

    func undoSoftDelete() {
        self.setPrimitiveValue(nil, forKey: "softDeletedAt")
        self.setPrimitiveValue(Date.now, forKey: "lastUpdatedAt")
        self.silentUpdateSyncStatus(.hasChanges)
    }

    func mergeServerToken(serverToken: ServerSyncToken) {
        precondition(serverToken.id.transientId == self.transientId)

        self.tokenId = serverToken.id.tokenId
        self.createdAt = serverToken.createdAt
        self.softDeletedAt = serverToken.softDeletedAt
        self.hardDeletedAt = serverToken.hardDeletedAt
        self.lastSyncedAt = serverToken.lastSyncedAt
        self.lastUpdatedAt = serverToken.lastUpdatedAt
        self.syncStatus = .init(rawValue: serverToken.syncStatus) ?? self.syncStatus

//        self.setPrimitiveValue(serverToken.id.tokenId, forKey: SyncToken.CodingKeys.tokenId.rawValue)
//        self.setPrimitiveValue(serverToken.createdAt, forKey: SyncToken.CodingKeys.createdAt.rawValue)
//        self.setPrimitiveValue(serverToken.softDeletedAt, forKey: SyncToken.CodingKeys.softDeletedAt.rawValue)
//        self.setPrimitiveValue(serverToken.hardDeletedAt, forKey: SyncToken.CodingKeys.hardDeletedAt.rawValue)
//        self.setPrimitiveValue(serverToken.lastSyncedAt, forKey: SyncToken.CodingKeys.lastSyncedAt.rawValue)
//        self.setPrimitiveValue(serverToken.lastUpdatedAt, forKey: SyncToken.CodingKeys.lastUpdatedAt.rawValue)
//        self.silentUpdateSyncStatus(.init(rawValue: serverToken.syncStatus) ?? self.syncStatus)
    }

    public func canMarkForHardDeletion() -> Bool {
        return self.isSoftDeleted
    }

    public func markForHardDeletion() {
        if self.canMarkForHardDeletion() {
            self.setPrimitiveValue(Date.now, forKey: "hardDeletedAt")
            self.setPrimitiveValue(Date.now, forKey: "lastUpdatedAt")
            self.syncStatus = .hasChanges
        }
    }

    private func silentUpdateSyncStatus(_ newStatus: SyncStatus) {
        self.setPrimitiveValue(newStatus.rawValue, forKey: "syncStatus_raw")
    }

    // MARK: SyncToken Core Data functions

    /// Prevents Core Data from ever deleting the object
    override public func validateForDelete() throws {
        // We can only delete the syncToken in these cases:
        // Case 1: The sync token was never synced to the server
        // Case 2: The record that this sync token points to was hard deleted, and the server was informed of the hard deletion

        // Case 1
        if self.lastSyncedAt == nil, self.tokenId == nil {
            return
        }

        // Case 2
        if let lastSyncedAt = self.lastSyncedAt,
           let softDeletedAt = self.softDeletedAt,
           let hardDeletedAt = self.hardDeletedAt,
           lastSyncedAt > softDeletedAt,
           lastSyncedAt > hardDeletedAt
        {
            return
        }

        throw SyncError.illegalDeleteAttempt("Cannot hard delete a sync token without the server being informed first!")
    }

    override public func didChangeValue(forKey key: String) {
        print("Synctoken changed in the property: \(key) to value: \(self.primitiveValue(forKey: key))")
    }
}

public enum SyncStatus: String {
    case synced
    case hasChanges
    case unknown
}
