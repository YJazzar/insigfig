//
//  MoneyTrxSyncPlanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/18/24.
//

import CoreData
import Foundation

/// All the public functions that views are expected to call into
class MoneyTrxSyncPlanner {
    public static func addAffectedRecords(vc: NSManagedObjectContext, syncPlan: SyncPlan) {
        self.getTransactions(vc, syncPlan)
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private static func getTransactions(_ vc: NSManagedObjectContext, _ syncPlan: SyncPlan) {
        let fetchRequest = MoneyTransactionRecord.fetchRequest()
        let allTransactions = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: fetchRequest)

        for transaction in allTransactions {
            guard let syncToken = transaction.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.addMoneyTrx(transaction)
        }
    }
}
