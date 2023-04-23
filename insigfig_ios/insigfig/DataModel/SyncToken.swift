//
//  SyncRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/3/23.
//

import CoreData
import Foundation

@objc(SyncToken)
public class SyncToken: NSManagedObject {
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

    override public func validateForDelete() throws {
        throw SyncError.illegalDeleteAttempt("Cannot delete a sync object! Check the call stack and investigate what's trying to delete it")
    }
}

public enum SyncStatus: String {
    case synced
    case hasChanges
    case unknown
}

public enum SyncError: Error {
    case illegalDeleteAttempt(String)
}

@objc(SyncableRecord)
public class SyncableRecord: NSManagedObject {
    var syncToken: SyncToken? {
        get { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
        set { fatalError("Did you forget to add and override 'syncToken' as a property inside of the parent CoreData model?") }
    }

    func softDelete() {
        self.syncToken?.deletedAt = Date.now
    }

    /// Throws an error because syncable records should not be hard deleted (until that's supported by the server at least)
    override public func validateForDelete() throws {
        throw SyncError.illegalDeleteAttempt("Cannot delete a Syncable Record!")
    }

    override public func willSave() {
        if self.syncToken == nil {
            // Hopefully unwrapping here doesn't crash on me in the future lol
            // (famous last works words ik)
            self.syncToken = self.createNewToken()
        }
        super.willSave()
    }

    override public func didChangeValue(forKey key: String) {
        self.syncToken?.lastUpdatedAt = Date.now
        print("Changed: \(key)")
        super.didChangeValue(forKey: key)
    }

    private func createNewToken() -> SyncToken {
        let token = SyncToken(context: self.managedObjectContext!)
        token.createdAt = Date.now
        token.lastUpdatedAt = token.createdAt

        // Throw stuff at the wall until a unique ID sticks haha
        repeat {
            do {
                token.clientId = UUID().uuidString
                try token.validateForInsert()
                break // break if we found a unique ID
            } catch {}
        } while true

        return token
    }
}
