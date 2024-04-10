//
//  CoreDataUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/29/23.
//

import CoreData
import Foundation

class CoreDataUtils {
    public static func loadRecord<T: NSManagedObject>(_ vc: NSManagedObjectContext, using objectID: NSManagedObjectID?) -> T? {
        guard let objectID else { return nil }
        do {
            let record = try vc.existingObject(with: objectID)
            if let castedRecord = record as? T {
                return castedRecord
            }

            _ = InSigError.create(
                vc: vc,
                title: "Could not cast a CoreData object to the correct type",
                msg: "We tried to load some record in CoreDataUtils.loadRecord for type T, but the cast to T failed"
            )

        } catch {
            _ = InSigError.create(
                vc: vc,
                title: "Unable to look up an entity from CoreData from an object ID",
                msg: "We tried to get some record in CoreDataUtils.loadRecord, but for some reason failed",
                inner_err: String(describing: error)
            )
        }

        return nil
    }

    public static func safeSaveChanges(_ vc: NSManagedObjectContext) {
        guard vc.hasChanges else { return }

        do {
            try vc.save()
        } catch {
            _ = InSigError.create(
                title: "Failed to save the new sync tokens",
                msg: "We tried to merge the server sync tokens with client ones, but core data refused to save things",
                inner_err: String(describing: error.localizedDescription)
            )
        }
        print("finished saving")
        print("has changes: \(vc.hasChanges)")
    }

    public static func wrappedFetchRequest<T: NSManagedObject>(_ vc: NSManagedObjectContext, fetchRequest: NSFetchRequest<T>) -> [T] {
        do {
            // Perform Fetch Request
            let allObjects = try vc.fetch(fetchRequest)
            return allObjects
        } catch {
            _ = InSigError.create(
                vc: vc,
                title: "Unable to fetch an entity from CoreData",
                msg: "We tried to fetch some records in CoreDataUtils.wrappedFetchRequest, but for some reason failed",
                inner_err: String(describing: error)
            )
        }
        return []
    }

    public static func fetchSingleObject<T: NSManagedObject>(_ vc: NSManagedObjectContext, fetchRequest: NSFetchRequest<T>) -> T? {
        let allObjects = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: fetchRequest)
        if allObjects.count == 1, let foundToken = allObjects.first {
            return foundToken
        }

        if allObjects.count > 1 {
            fatalError("We expected 0 or 1 record in this fetch request, but instead found \(allObjects.count) objects")
        }

        return nil
    }

    /// Fetches an existing sync token matching the current struct, or creates a new one
    public static func fetchSyncTokenOrCreateNew(_ vc: NSManagedObjectContext, usingRef tokenRef: SyncTokenRef) -> SyncToken {
        // First check if we have a SyncToken with the same tokenId
        if let tokenId = tokenRef.tokenId {
            let request: NSFetchRequest = SyncToken.fetchRequest()
            request.predicate = NSPredicate(format: "tokenId == %@", tokenId as NSUUID)
            if let foundToken = CoreDataUtils.fetchSingleObject(vc, fetchRequest: request) {
                return foundToken
            }
        }

        // Otherwise, check if there's a match with a transient ID
        if let transientId = tokenRef.transientId {
            let request: NSFetchRequest = SyncToken.fetchRequest()
            request.predicate = NSPredicate(format: "transientId == %@", transientId)
            if let foundToken = CoreDataUtils.fetchSingleObject(vc, fetchRequest: request) {
                return foundToken
            }
        }

        // If that fails too, then just create a new token (we must be receiving a token that we don't know anything about just yet)
        return SyncToken.createNewToken(vc: vc)
    }

    /// Fetches a record with a sync token matching the passed in ref
    public static func fetchRecord<T: SyncableRecord>(_ vc: NSManagedObjectContext, usingRef tokenRef: SyncTokenRef, usingRequest request: NSFetchRequest<T>) -> T? {
        // First check if we have a SyncToken with the same tokenId
        if let tokenId = tokenRef.tokenId {
            request.predicate = NSPredicate(format: "syncToken.tokenId == %@", tokenId as NSUUID)
            if let foundRecord = CoreDataUtils.fetchSingleObject(vc, fetchRequest: request) {
                return foundRecord
            }
        }

        // Otherwise, check if there's a match with a transient ID
        if let transientId = tokenRef.transientId {
            request.predicate = NSPredicate(format: "syncToken.transientId == %@", transientId)
            if let foundRecord = CoreDataUtils.fetchSingleObject(vc, fetchRequest: request) {
                return foundRecord
            }
        }

        // If that fails too, then just create a new token (we must be receiving a token that we don't know anything about just yet)
        return nil // SyncToken.createNewToken(vc: vc)
    }

    /// Deletes all records from an entity (using the provided request). It does so using an NSBatchDeleteRequest, which operates on the persistence layer,
    /// rather than the context layer, and then merges all the changes to the view context.
    public static func deleteEntity(_ vc: NSManagedObjectContext, using request: NSFetchRequest<NSFetchRequestResult>) {
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: request)
        deleteRequest.resultType = .resultTypeObjectIDs

        // Perform the batch delete
        let batchDelete = try? vc.execute(deleteRequest) as? NSBatchDeleteResult
        guard let deleteResult = batchDelete?.result as? [NSManagedObjectID]
        else { return }

        let deletedObjects: [AnyHashable: Any] = [
            NSDeletedObjectsKey: deleteResult
        ]

        // Merge the delete changes into the managed
        // object context
        NSManagedObjectContext.mergeChanges(
            fromRemoteContextSave: deletedObjects,
            into: [vc]
        )
    }
}
