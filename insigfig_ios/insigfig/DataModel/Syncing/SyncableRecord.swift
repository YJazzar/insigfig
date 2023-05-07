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

    // MARK: Helper functions

    /// Function that other classes can override to hook into right after the syncToken attached to the current record
    /// is marked as deleted
    func onSoftDelete() {}

    /// Function that other classes can override to use as a hook to decide if the current record can be soft-deleted
    func canSoftDelete() -> Bool { return true }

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
            _ = InSigError(
                title: "Failed to soft delete record from the entity: \(self.entity)",
                msg: "Maybe there was a previous validation error",
                inner_err: String(describing: error)
            )
        }
//        for (attributeName, description) in self.entity.propertiesByName {
//            let value = self.value(forKey: attributeName)
//            print("----------------------------------")
//            // print("\(value)")
//            // Recursively soft delete
//            if let syncableRecord = value as? SyncableRecord {
//                print("Recursively deleting: \(attributeName)")
//                syncableRecord.softDelete()
//            } else if let arrSet = value as? NSOrderedSet {
//                print("we found a set! \(attributeName)")
//                print("value: \(arrSet.array)")
//                if let arrValues = arrSet.array as? [SyncableRecord] {
//                    print("Recursively deleting: \(attributeName)")
//                    for value in arrValues {
//                        value.softDelete()
//                    }
//                }
//            } else {
//                print("Not deleting: \(attributeName)")
//            }
        ////            print("value: \(value)")
        ////            print("description: \(description)")
//        }
//        print("Done\n\n")
    }

    /// Returns whether the record was soft deleted
    func isSoftDeleted() -> Bool {
        return self.syncToken?.isSoftDeleted ?? false
    }

    // MARK: Overriding Core Data default behavior

    var syncToken: SyncToken? {
        get { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
        set { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
    }

    override public func willSave() {
        if self.syncToken == nil {
            self.syncToken = self.createNewToken()
        }
        super.willSave()
    }

    override public func didChangeValue(forKey key: String) {
        self.syncToken?.lastUpdatedAt = Date.now
        self.syncToken?.syncStatus = .hasChanges
        print("Syncable record had changes in the property: \(key)")
        super.didChangeValue(forKey: key)
    }

    /// Throws an error because syncable records should not be hard deleted (until that's supported by the server at least)
    override public func validateForDelete() throws {
        throw SyncError.illegalDeleteAttempt("Cannot delete a Syncable Record!")
    }

    // MARK: Private helper functions

    /// Creates a new syncToken with the correct default values
    private func createNewToken() -> SyncToken {
        let token = SyncToken(context: self.managedObjectContext!)
        token.createdAt = Date.now
        token.lastUpdatedAt = token.createdAt

        // Throw stuff at the wall until a unique ID sticks haha
        repeat {
            do {
                token.clientId = UUID()
                try token.validateForInsert()
                break // break if we found a unique ID
            } catch {}
        } while true

        return token
    }
}
