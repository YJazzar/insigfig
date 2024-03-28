//
//  Persistence.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import CoreData

class PersistenceController: ObservableObject {
    // Mocking related properties
    static var usePreviewViewContext: Bool = false
    private static var preview: PersistenceController = .getNewInMemoryContext()

    // The actual persistence controller instance for the running app as a singleton
    private static let shared = PersistenceController()

    // Stores the container that has a reference to the main thread's view context
    private let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "insigfig")
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }

        container.loadPersistentStores(completionHandler: { description, error in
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
        container.viewContext.automaticallyMergesChangesFromParent = true

        if !inMemory {
            // Properly handle regular saves from child contexts
            NotificationCenter.default.addObserver(self, selector: #selector(backgroundContextDidSave(notification:)), name: .NSManagedObjectContextDidSave, object: nil)
            // Properly handle NSBatchDeleteRequest merges (like the one in `CoreDataUtils.deleteEntity()`)
            NotificationCenter.default.addObserver(self, selector: #selector(backgroundContextDidSave(notification:)), name: .NSManagedObjectContextDidMergeChangesObjectIDs, object: nil)
        }
    }

    @objc func backgroundContextDidSave(notification: Notification) {
        guard let notificationContext = notification.object as? NSManagedObjectContext else { return }

        let context = PersistenceController.getViewContext()

        guard notificationContext !== context else {
            return
        }

        context.perform {
            context.mergeChanges(fromContextDidSave: notification)
        }
    }

    private static func getNewInMemoryContext() -> PersistenceController {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext

        do {
            try viewContext.save()
        } catch {
            // Replace this implementation with code to handle the error appropriately.
            // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
        return result
    }

    /// This function should be used for anything that needs to get the context explicitly
    static func getViewContext() -> NSManagedObjectContext {
        if PersistenceController.usePreviewViewContext {
            return PersistenceController.preview.container.viewContext
        }
        // Thread.callStackSymbols.forEach { print($0) }
        return PersistenceController.shared.container.viewContext
    }

    static func getNewBackgroundContext() async -> NSManagedObjectContext {
        return await MainActor.run {
            let context: NSManagedObjectContext
            if PersistenceController.usePreviewViewContext {
                context = PersistenceController.preview.container.newBackgroundContext()
            } else {
                context = PersistenceController.shared.container.newBackgroundContext()
            }

            context.automaticallyMergesChangesFromParent = true
            return context
        }
    }
}

// Methods purely for mocking data
extension PersistenceController {
    /// Called by SwiftUI view previews to setup a new in memory context and add mock data to it
    static func mockPreviewData() {
        PersistenceController.usePreviewViewContext = true
        PersistenceController.preview = getNewInMemoryContext()
        let vc = PersistenceController.getViewContext()

        let testArr = ["one", "one two", "three", "okay", "something", "here", "boom"]

        for test in testArr {
            print(test)
            let temp = CategoryRecord(context: vc)
            temp.name = test
            temp.descriptor = CategoryDescriptors.TB_RecipeCategory.rawValue
        }

        var tempCategory: CategoryRecord?
        for j in 0 ... 4 {
            tempCategory = CategoryRecord(context: vc)
            tempCategory?.name = "Category \(j)"
            tempCategory?.descriptor = CategoryDescriptors.TB_RecipeCategory.rawValue

            for i in 0 ... 3 {
                _ = TnyByteMocks.generateRandomRecipe(
                    context: vc,
                    title: "Recipe [\(i)] \(DateUtils.compactPrintDate(Date.now))",
                    category: tempCategory
                )
            }
        }

        let log = LoggerFactory("dsfsd")
        for i in 1 ... 3 {
            log.log(level: .info, "\(i): one", context: vc)
            log.log(level: .debug, "\(i): HiiiiHiiiiHiiiiHiiiiHiiiiHiiiiHiiiiHiiiiHiiii", context: vc)
            log.log(level: .error, "\(i): two", context: vc)
            log.log(level: .warning, "\(i): two", context: vc)
            log.log(level: .unknown, "\(i): two", context: vc)
        }

        do {
            try vc.save()
        } catch {
            // Replace this implementation with code to handle the error appropriately.
            // fatalError() causes the application to generate a crash log and terminate. You should not use this function in a shipping application, although it may be useful during development.
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}
