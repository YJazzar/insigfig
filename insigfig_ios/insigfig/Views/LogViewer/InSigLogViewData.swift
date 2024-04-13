//
//  InSigLogViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/10/24.
//

import CoreData
import Foundation
import SwiftUI

/// This class will be used to convert the Core Data model into a format that's easy to display
public class InSigLogViewData: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    @Published public var logs: [InSigLog]
    @Published public var errors: [Persistent_InSigError]

    private let viewContext: NSManagedObjectContext
    private let logsResultsController: NSFetchedResultsController<InSigLog>
    private let errorsResultsController: NSFetchedResultsController<Persistent_InSigError>

    override init() {
        self.logs = []
        self.errors = []
        self.viewContext = LoggingPersistenceContext.viewContext

        self.logsResultsController = NSFetchedResultsController(
            fetchRequest: InSigLog.fetchSortedLogs(),
            managedObjectContext: self.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil)

        self.errorsResultsController = NSFetchedResultsController(
            fetchRequest: Persistent_InSigError.fetchSortedErrors(),
            managedObjectContext: self.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil)

        super.init()

        self.logsResultsController.delegate = self
        self.errorsResultsController.delegate = self
        try! self.logsResultsController.performFetch()
        try! self.errorsResultsController.performFetch()

        Task { @MainActor in
            self.refresh()
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        if controller == self.logsResultsController {
            let newRecords = controller.fetchedObjects as? [InSigLog] ?? []
            Task { @MainActor in
                self.logs = newRecords
            }
        } else if controller == self.errorsResultsController {
            let newRecords = controller.fetchedObjects as? [Persistent_InSigError] ?? []
            Task { @MainActor in
                self.errors = newRecords
            }
        }
    }

    @MainActor public func refresh() {
        self.logs = self.logsResultsController.fetchedObjects ?? []
        self.errors = self.errorsResultsController.fetchedObjects ?? []
    }

    func deleteAllLogs() {
        CoreDataUtils.deleteEntity(self.viewContext, using: InSigLog.fetchRequest())
        CoreDataUtils.safeSaveChanges(self.viewContext)
    }

    func deleteAllErrors() {
        CoreDataUtils.deleteEntity(self.viewContext, using: Persistent_InSigError.fetchRequest())
        CoreDataUtils.safeSaveChanges(self.viewContext)
    }

    func deleteErrors(_ indexSet: IndexSet) {
        withAnimation {
            for index in indexSet {
                self.viewContext.delete(self.errors[index])
            }
        }
    }
}
