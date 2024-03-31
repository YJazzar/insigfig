//
//  CoreDataUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/29/23.
//

import CoreData
import Foundation

class CoreDataUtils {
    public static func wrappedFetchRequest<T: NSManagedObject>(fetchRequest: NSFetchRequest<T>, vc: NSManagedObjectContext) -> [T] {
        // return vc.performAndWait {
            do {
                // Perform Fetch Request
                let allObjects = try vc.fetch(fetchRequest)
                return allObjects
            } catch {
                _ = InSigError(
                    title: "Unable to fetch an entity from CoreData",
                    msg: "We tried to fetch some records in CoreDataUtils.wrappedFetchRequest, but for some reason failed",
                    inner_err: String(describing: error),
                    context: vc
                )
            }
            return []
        // }
    }

    public static func fetchSingleObject<T: NSManagedObject>(fetchRequest: NSFetchRequest<T>, vc: NSManagedObjectContext) -> T? {
        let allObjects = CoreDataUtils.wrappedFetchRequest(fetchRequest: fetchRequest, vc: vc)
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
            if let foundToken = CoreDataUtils.fetchSingleObject(fetchRequest: request, vc: vc) {
                return foundToken
            }
        }

        // Otherwise, check if there's a match with a transient ID
        if let transientId = tokenRef.transientId {
            let request: NSFetchRequest = SyncToken.fetchRequest()
            request.predicate = NSPredicate(format: "transientId == %@", transientId)
            if let foundToken = CoreDataUtils.fetchSingleObject(fetchRequest: request, vc: vc) {
                return foundToken
            }
        }

        // If that fails too, then just create a new token (we must be receiving a token that we don't know anything about just yet)
        return SyncToken.createNewToken(vc: vc)
    }

    /// Fetches a record with a sync token matching the passed in ref
    public static func fetchRecord<T: SyncableRecord>(usingRef tokenRef: SyncTokenRef, usingRequest request: NSFetchRequest<T>, _ vc: NSManagedObjectContext) -> T? {
        // First check if we have a SyncToken with the same tokenId
        if let tokenId = tokenRef.tokenId {
            request.predicate = NSPredicate(format: "syncToken.tokenId == %@", tokenId as NSUUID)
            if let foundRecord = CoreDataUtils.fetchSingleObject(fetchRequest: request, vc: vc) {
                return foundRecord
            }
        }

        // Otherwise, check if there's a match with a transient ID
        if let transientId = tokenRef.transientId {
            request.predicate = NSPredicate(format: "syncToken.transientId == %@", transientId)
            if let foundRecord = CoreDataUtils.fetchSingleObject(fetchRequest: request, vc: vc) {
                return foundRecord
            }
        }

        // If that fails too, then just create a new token (we must be receiving a token that we don't know anything about just yet)
        return nil // SyncToken.createNewToken(vc: vc)
    }

    /// Deletes all records from an entity (using the provided request). It does so using an NSBatchDeleteRequest, which operates on the persistence layer,
    /// rather than the context layer, and then merges all the changes to the view context.
    public static func deleteEntity(using request: NSFetchRequest<NSFetchRequestResult>, _ vc: NSManagedObjectContext) {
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
