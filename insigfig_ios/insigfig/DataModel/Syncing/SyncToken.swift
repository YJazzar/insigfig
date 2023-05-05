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
        return self.deletedAt != nil
    }

    // MARK: SyncToken helper functions
    func softDelete() {
        self.deletedAt = Date.now
        self.syncStatus = .hasChanges
    }

    func mergeServerToken(serverToken: ServerSyncToken) {
        precondition(serverToken.clientId == serverToken.clientId)

        self.serverId = serverToken.serverId
        self.syncStatus = .init(rawValue: serverToken.syncStatus) ?? self.syncStatus
        self.clientId = serverToken.clientId
        self.createdAt = serverToken.createdAt
        self.deletedAt = serverToken.deletedAt
        self.lastSyncedAt = serverToken.lastSyncedAt
        self.lastUpdatedAt = serverToken.lastUpdatedAt
    }

    // MARK: SyncToken Core Data functions

    /// Prevents Core Data from ever deleting the object
    override public func validateForDelete() throws {
        throw SyncError.illegalDeleteAttempt("Cannot delete a sync object! Check the call stack and investigate what's trying to delete it")
    }
}

public enum SyncStatus: String {
    case synced
    case hasChanges
    case unknown
}
