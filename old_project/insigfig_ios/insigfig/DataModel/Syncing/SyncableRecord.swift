//
//  SyncableRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import CoreData
import Foundation

/// A class used as the super class for all NSManagedObjects that we expect to need syncing
@objc(SyncableRecord)
public class SyncableRecord: NSManagedObject {
//    private static let logger = LoggerFactory("SyncableRecord")

    // MARK: Overridable functions

    /// Function that other classes can override to hook into right after the syncToken attached to the current record
    /// is marked as deleted
    func onSoftDelete() {}

    /// Function that other classes can override to use as a hook to decide if the current record can be soft-deleted
    func canSoftDelete() -> Bool { return true }

    /// Function that other classes can override to hook into right after the syncToken attached to the current record
    /// is un-marked as soft deleted
    func onUndoSoftDelete() {}

    // MARK: Deletion/un-deletion logic

    func hardDelete() {
        guard self.syncToken != nil else { return }
        guard let viewContext = self.managedObjectContext else { return }

        // Check ahead of time if the deletion is valid.
        // For now, we will assume that records can only be hard deleted if the associated syncToken can also be hard deleted

        do {
            self.syncToken?.markForHardDeletion()
            try viewContext.save()
        } catch {
            _ = InSigError.create(
                title: "Could not hard delete a syncable record",
                msg: "Maybe we assumed something about the syncToken state that wasn't satisfied",
                inner_err: String(describing: error)
            )
        }
    }

    func undoSoftDelete() {
        guard let syncToken = self.syncToken else { return }
        guard syncToken.isSoftDeleted == true else { return }
        guard syncToken.hardDeletedAt == nil else { return }

        syncToken.undoSoftDelete()
        self.onUndoSoftDelete()

        do {
            try self.managedObjectContext?.save()
        } catch {
            _ = InSigError.create(
                title: "Failed to undo soft delete record from the entity: \(self.entity)",
                msg: "Maybe there was a previous validation error",
                inner_err: String(describing: error)
            )
        }
    }

    /// Will mark the record for soft deletion
    func softDelete() {
        guard let syncToken = self.syncToken else { return }
        guard syncToken.isSoftDeleted == false else { return }

        if self.canSoftDelete() {
            syncToken.softDelete()
            self.onSoftDelete()
        }

        do {
            try self.managedObjectContext?.save()
        } catch {
            _ = InSigError.create(
                title: "Failed to soft delete record from the entity: \(self.entity)",
                msg: "Maybe there was a previous validation error",
                inner_err: String(describing: error)
            )
        }
    }

    /// Returns whether the record was soft deleted
    func isSoftDeleted() -> Bool {
        return self.syncToken?.isSoftDeleted ?? false
    }

    // MARK: Other helper functions

    /// If we want to discard the sync token that was automatically created when a SyncableRecord is first
    /// created, then this function can do the job (for example when we're saving a
    func setSyncToken(newToken: SyncToken) {
        if let oldToken = self.syncToken {
            self.syncToken = newToken
            self.managedObjectContext!.delete(oldToken)
        } else {
            self.syncToken = newToken
        }
    }

    /// For some record (such as AssetRecords), they need to have the ability to mutate themselves without causing
    /// the record to be resent to the sever. This function can be used after the mutations are done to reset the updated timestamp
    /// back to a state that wouldn't cause the record to be resent
//    func markRecordAsSynced() {
//        self.syncToken?.lastUpdatedAt = self.syncToken?.lastSyncedAt
//        self.syncToken?.changedProps = []
//    }

    // MARK: Overriding Core Data default behavior

    var syncToken: SyncToken? {
        // swiftlint: disable unused_setter_value
        get { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
        set { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
        // swiftlint: enable unused_setter_value
    }

    override public func awakeFromInsert() {
        if self.syncToken == nil {
            self.syncToken = SyncToken.createNewToken(vc: self.managedObjectContext!)
//            setPrimitiveValue(SyncToken.createNewToken(vc: self.managedObjectContext!), forKey: "syncToken")
        }
    }

    override public func didChangeValue(forKey key: String) {
//        print("Syncable record had changes in the property: \(key)")
        if key != "syncToken", key != "clientProps" {
            self.syncToken?.lastUpdatedAt = Date.now
            self.syncToken?.syncStatus = .hasChanges
            super.didChangeValue(forKey: key)
            self.syncToken?.changedProps.append(key)
        }
    }

    /// Throws an error because syncable records should not be hard deleted (until that's supported by the server at least)
    override public func validateForDelete() throws {
        // There are two cases where we allow a hard deletion
        // Case 1: If the token/record has never been synced to the server (the server has no clue it exists)
        // Case 2: When the token/record has been synced then make sure the token was soft deleted at some point

        // Case 1
        guard let syncToken = self.syncToken else { return }

        // Case 2
        if syncToken.isSoftDeleted {
            return
        }

        throw SyncError.illegalDeleteAttempt("Cannot delete a Syncable Record without first soft deleting it!")
    }
}
