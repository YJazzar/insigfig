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

    var changedProps: [String] = []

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

    var tokenRef: SyncTokenRef {
        SyncTokenRef(
            tokenId: self.tokenId, // ?? UUID(uuidString: "00000000-0000-0000-0000-000000000000"),
            transientId: self.transientId)
    }

    /// Computed property to determine if the object has been soft-deleted or not
    var isSoftDeleted: Bool {
        return self.softDeletedAt != nil
    }

    // MARK: SyncToken helper functions
    func softDelete() {
        self.softDeletedAt = .now
        self.lastUpdatedAt = .now
        self.silentUpdateSyncStatus(.hasChanges)
    }

    func undoSoftDelete() {
        self.softDeletedAt = nil
        self.lastUpdatedAt = .now
        self.silentUpdateSyncStatus(.hasChanges)
    }

    public func canMarkForHardDeletion() -> Bool {
        return self.isSoftDeleted
    }

    public func markForHardDeletion() {
        if self.canMarkForHardDeletion() {
            self.hardDeletedAt = .now
            self.lastUpdatedAt = .now
            self.syncStatus = .hasChanges
        }
    }

    /// This function should be used to determine if a record needs to be sent to the server
    public func isTokenOutOfDate() -> Bool {
        // If there is no tokenId attached, assume it's never been synced
        if self.tokenId == nil {
            return true
        }

        // Check if the status was set to .hasChanges
//        if token.syncStatus == .hasChanges {
//            return true
//        }

        // Check if the last updated at time was after the last synced time
        if let lastUpdatedAt = self.lastUpdatedAt, let lastSyncedAt = self.lastSyncedAt {
            return lastUpdatedAt > lastSyncedAt
        }

        return true
    }

    /// Creates a new syncToken with the correct default values
    public static func createNewToken(vc: NSManagedObjectContext) -> SyncToken {
        let token = SyncToken(context: vc)
        token.createdAt = Date.now
        token.lastUpdatedAt = token.createdAt
        token.transientId = "\(UUID())-\(Date.now)"

        return token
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
        // Case 3: The record has already been synced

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

        // Case 3
        if !self.isTokenOutOfDate() { return }

        throw SyncError.illegalDeleteAttempt("Cannot hard delete a sync token without the server being informed first!")
    }

    override public func didChangeValue(forKey key: String) {
//        print("Synctoken changed in the property: \(key) to value: \(self.primitiveValue(forKey: key))")
    }
}

public enum SyncStatus: String, Encodable, Decodable {
    case synced
    case hasChanges
    case isSyncing
    case unknown
}
