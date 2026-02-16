//
//  MoneyTransactionRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import CoreData
import Foundation

@objc(MoneyTransactionRecord)
public class MoneyTransactionRecord: SyncableRecord {
    @nonobjc class func fetchRequest() -> NSFetchRequest<MoneyTransactionRecord> {
        return NSFetchRequest<MoneyTransactionRecord>(entityName: "MoneyTransactionRecord")
    }

    @nonobjc class func sortedTransactions() -> NSFetchRequest<MoneyTransactionRecord> {
        let request = NSFetchRequest<MoneyTransactionRecord>(entityName: "MoneyTransactionRecord")
        request.sortDescriptors = [NSSortDescriptor(key: #keyPath(MoneyTransactionRecord.date), ascending: true)]
        request.predicate = NSPredicate(format: "%K == NIL && %K == NIL",
                                        #keyPath(MoneyTransactionRecord.syncToken.softDeletedAt),
                                        #keyPath(MoneyTransactionRecord.syncToken.hardDeletedAt))
        return request
    }

    @NSManaged var date: Date?
    @NSManaged var amountChange: NSDecimalNumber?
    @NSManaged public var seller: CategoryRecord?
    @NSManaged public var category: CategoryRecord?
    @NSManaged public var title: String?
    @NSManaged public var notes: String?
    @NSManaged override var syncToken: SyncToken?

    override public func canSoftDelete() -> Bool {
        return true
    }
}
