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
