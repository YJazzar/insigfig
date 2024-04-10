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

    private let viewContext: NSManagedObjectContext
    private let fetchedResultsController: NSFetchedResultsController<InSigLog>

    override init() {
        self.logs = []
        self.viewContext = LoggingPersistenceContext.viewContext
        self.fetchedResultsController = NSFetchedResultsController(
            fetchRequest: InSigLog.fetchSortedLogs(),
            managedObjectContext: self.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil)
        super.init()

        self.fetchedResultsController.delegate = self
        try! self.fetchedResultsController.performFetch()

        Task { @MainActor in
            self.refresh()
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        let newRecords = controller.fetchedObjects as? [InSigLog] ?? []

        Task { @MainActor in
            self.logs = newRecords
        }
    }

    @MainActor public func refresh() {
        self.logs = self.fetchedResultsController.fetchedObjects ?? []
    }

    func deleteAllLogs() {
        CoreDataUtils.deleteEntity(self.viewContext, using: InSigLog.fetchRequest())
        CoreDataUtils.safeSaveChanges(self.viewContext)
    }
}
