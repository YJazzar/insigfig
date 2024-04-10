//
//  PersistenceController.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/10/24.
//

import CoreData
import Foundation

public class PersistenceController: ObservableObject {
    public enum PersistenceContainerType: String {
        // raw value is the coredata model file name
        case insigfig
        case insigfig_logs
    }

    // Stores the container that has a reference to the main thread's view context
    private let container: NSPersistentContainer

    public var viewContext: NSManagedObjectContext {
        return self.container.viewContext
    }

    init(inMemory: Bool = false, containerType: PersistenceContainerType) {
        self.container = NSPersistentContainer(name: containerType.rawValue)
        if inMemory {
            self.container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }

        self.container.loadPersistentStores(completionHandler: { description, error in
            if let error = error as NSError? {
                // Replace this implementation with code to handle the error appropriately.
                // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.

                /*
                 Typical reasons for an error here include:
                 * The parent directory does not exist, cannot be created, or disallows writing.
                 * The persistent store is not accessible, due to permissions or data protection when the device is locked.
                 * The device is out of space.
                 * The store could not be migrated to the current model version.
                 Check the error message to determine what the actual problem was.
                 */
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        })
        self.container.viewContext.automaticallyMergesChangesFromParent = true
        self.container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

        if !inMemory {
            // Properly handle regular saves from child contexts
            NotificationCenter.default.addObserver(self, selector: #selector(backgroundContextDidSave(notification:)), name: .NSManagedObjectContextDidSave, object: nil)
            // Properly handle NSBatchDeleteRequest merges (like the one in `CoreDataUtils.deleteEntity()`)
            NotificationCenter.default.addObserver(self, selector: #selector(backgroundContextDidSave(notification:)), name: .NSManagedObjectContextDidMergeChangesObjectIDs, object: nil)
        }
    }

    @objc func backgroundContextDidSave(notification: Notification) {
        guard let notificationContext = notification.object as? NSManagedObjectContext else { return }

        let context = self.viewContext

        guard notificationContext !== context else {
            return
        }

        context.perform {
            context.mergeChanges(fromContextDidSave: notification)
        }
    }

    func getNewBackgroundContext() -> NSManagedObjectContext {
        let context: NSManagedObjectContext = self.container.newBackgroundContext()
        context.automaticallyMergesChangesFromParent = true
        return context
    }
}
