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
        self.getTransactionCategories(vc, syncPlan)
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

    private static func getTransactionCategories(_ vc: NSManagedObjectContext, _ syncPlan: SyncPlan) {
        let fetchRequest = CategoryRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "descriptor == %@ OR descriptor == %@",
            CategoryDescriptors.TW_MoneyTransaction.rawValue,
            CategoryDescriptors.TW_StoreList.rawValue
        )

        // Sync all category objects that need syncing
        let allCategories = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: fetchRequest)
        for categoryToSync in allCategories {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.addCategory(categoryToSync)
        }
    }
}
