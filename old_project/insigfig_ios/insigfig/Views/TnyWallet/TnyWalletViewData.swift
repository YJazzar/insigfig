//
//  TnyWalletViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/18/24.
//

import CoreData
import Foundation
import SwiftUI

/// This class will be used to convert the Core Data model into a format that's easy to display
@Observable()
public class TnyWalletViewData: NSObject, NSFetchedResultsControllerDelegate {
    private(set) var isReloading: Bool
    private(set) var trendData: [DateTrend]
    private(set) var transactionRecords: [MoneyTransactionRecord]

    private let fetchedResultsController: NSFetchedResultsController<MoneyTransactionRecord>

    override init() {
        self.isReloading = false
        self.trendData = []
        self.transactionRecords = []
        self.fetchedResultsController = NSFetchedResultsController(
            fetchRequest: MoneyTransactionRecord.sortedTransactions(),
            managedObjectContext: InSigfigPersistenceController.getInstance().viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil)

        super.init()

        fetchedResultsController.delegate = self
        try! fetchedResultsController.performFetch()
        let records = fetchedResultsController.fetchedObjects ?? []

        Task { @MainActor in
            self.reSummarizeData(data: records)
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        let newRecords = controller.fetchedObjects as? [MoneyTransactionRecord] ?? []

        Task { @MainActor in
            self.reSummarizeData(data: newRecords)
        }
    }

    @MainActor public func refresh() {
        self.reSummarizeData(data: self.fetchedResultsController.fetchedObjects ?? [])
    }

    /// When the list of recipes changes, this function can be used to re-compute the view data
    @MainActor private func reSummarizeData(data: [MoneyTransactionRecord]) { // FetchedResults<RecipeRecord>) {
        withAnimation {
            self.isReloading = true
            self.transactionRecords = data
        }

        Task {
            let newTrendData = self.reSummarizeDataBackgroundTask(data: data)
            await MainActor.run {
                withAnimation {
                    self.trendData = newTrendData
                    self.isReloading = false
                }
            }
        }
    }

    /// Once we're in a background thread, this function will be used to actually sort the new recipes into the data structure we need
    private func reSummarizeDataBackgroundTask(data: [MoneyTransactionRecord]) -> [DateTrend] {
        var groupedRecords = Dictionary(grouping: data) {
            if let date = $0.date {
                return Calendar.current.startOfDay(for: date)
            }

            return Date.distantFuture
        }

        groupedRecords[Date.distantFuture] = nil

        return groupedRecords.compactMap { dateKey, transactionRecords in
            let totalAmountChanged = transactionRecords.reduce(Decimal(0)) { currentValue, nextRecord in
                if nextRecord.isSoftDeleted() {
                    return currentValue
                }

                return currentValue + ((nextRecord.amountChange ?? 0) as Decimal)
            }

            return DateTrend(date: dateKey, amountChange: totalAmountChanged)
        }.sorted {
            $0.date < $1.date
        }
    }

    @MainActor public func onDeleteTransaction(at offsets: IndexSet) {
        for index in offsets {
            if index < self.transactionRecords.count {
                let record = self.transactionRecords[index]
                record.softDelete()
            }
        }
        CoreDataUtils.safeSaveChanges(InSigfigPersistenceController.viewContext)
        self.refresh()
    }

    public struct DateTrend {
        public let date: Date
        public let amountChange: Decimal
    }
}
