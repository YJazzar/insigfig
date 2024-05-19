//
//  CR_MoneyTransactionRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/18/24.
//

import CoreData
import Foundation

struct CR_MoneyTransactionRecord: CodableRecordProtocol {
    typealias DestRecord = MoneyTransactionRecord

    var title: String?
    var categoryRef: SyncTokenRef
    var sellerRef: SyncTokenRef
    var date: Date
    var amountChange: Decimal
    var notes: String?
    var syncToken: CR_SyncToken

    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> MoneyTransactionRecord {
        let destRecord: MoneyTransactionRecord? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let trxRecord = destRecord ?? CoreDataUtils.fetchRecord(vc, usingRef: self.syncToken.id, usingRequest: MoneyTransactionRecord.fetchRequest())

        // If we found an existing category linked to the token, then merge with the record
        if let trxRecord {
            self.doMerge(vc, destRecord: trxRecord)
            // Update the sync token record after the merge to ensure the lastUpdatedAt timestamp is accurate
            _ = self.syncToken.mergeToRecord(vc: vc, destRecordId: trxRecord.syncToken?.objectID)
            return trxRecord
        }

        // Otherwise, we need to create a new recipe record

        // Create a sync token
        let token = self.syncToken.mergeToRecord(vc: vc, destRecordId: nil)

        // Create the new record
        let newTrxRecord = MoneyTransactionRecord(context: vc)
        self.doMerge(vc, destRecord: newTrxRecord)

        // Set the synctoken and return the new record
        newTrxRecord.setSyncToken(newToken: token)
        return newTrxRecord
    }

    public static func toCodable(fromRecord: MoneyTransactionRecord?) -> CR_MoneyTransactionRecord? {
        guard let fromRecord else { return nil }
        guard let syncToken = fromRecord.syncToken else { return nil }
        guard let syncToken = CR_SyncToken.toCodable(fromRecord: syncToken) else { return nil }
        guard let categoryRef = fromRecord.category?.syncToken?.tokenRef else { return nil }
        guard let sellerRef = fromRecord.seller?.syncToken?.tokenRef else { return nil }
        guard let date = fromRecord.date else { return nil }
        guard let amountChange = fromRecord.amountChange as? Decimal else { return nil }

        return CR_MoneyTransactionRecord(
            categoryRef: categoryRef,
            sellerRef: sellerRef,
            date: date,
            amountChange: amountChange,
            syncToken: syncToken)
    }

    private func doMerge(_ vc: NSManagedObjectContext, destRecord: MoneyTransactionRecord) {
        // Look up the categories based on refs
        let categoryRecord = CoreDataUtils.fetchRecord(vc, usingRef: self.categoryRef, usingRequest: CategoryRecord.fetchRequest())
        let sellerRecord = CoreDataUtils.fetchRecord(vc, usingRef: self.sellerRef, usingRequest: CategoryRecord.fetchRequest())

        // Set all the data
        destRecord.title = self.title
        destRecord.category = categoryRecord
        destRecord.seller = sellerRecord
        destRecord.amountChange = self.amountChange as NSDecimalNumber
        destRecord.date = self.date
        destRecord.notes = self.notes
    }
}
