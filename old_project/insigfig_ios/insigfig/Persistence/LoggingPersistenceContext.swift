//
//  LoggingPersistenceContext.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/10/24.
//

import CoreData
import Foundation

class LoggingPersistenceContext: ObservableObject {
    // Singleton logic
    private static var instance: LoggingPersistenceContext?
    public static func getInstance(inMemory: Bool = false) -> LoggingPersistenceContext {
        guard inMemory == false else { return .init(inMemory: true) }

        if let instance = self.instance {
            return instance
        }

        self.instance = .init(inMemory: false)
        return instance!
    }

    // Computed properties
    static var viewContext: NSManagedObjectContext {
        return LoggingPersistenceContext.getInstance().viewContext
    }

    var viewContext: NSManagedObjectContext {
        return self.persistenceController.viewContext
    }

    // Stores the container that has a reference to the main thread's view context
    private let persistenceController: PersistenceController

    private init(inMemory: Bool) {
        self.persistenceController = PersistenceController(inMemory: inMemory, containerType: .insigfig_logs)
    }

    static func getNewBackgroundContext() -> NSManagedObjectContext {
        return LoggingPersistenceContext.getInstance().persistenceController.getNewBackgroundContext()
    }
}
