//
//  MoneyTransactionReflection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import Foundation
import SwiftUI

@Observable()
class MoneyTransactionReflection {
    public var title: String
    public var notes: String
    public var amountChange: Decimal
    public var category: CategoryRecord?
    public var seller: CategoryRecord?
    public var date: Date
    public var errors: ReflectionValidationResult?

    init(title: String?,
         notes: String?,
         amountChange: Decimal,
         category: CategoryRecord?,
         seller: CategoryRecord?,
         date: Date?)
    {
        self.title = title ?? ""
        self.notes = notes ?? ""
        self.amountChange = amountChange
        self.category = category
        self.seller = seller
        self.date = date ?? .now
        self.errors = nil
    }
}

// MARK: Helper functions to convert Reflection <-> CoreData model
extension MoneyTransactionReflection {
    /// Using a core data recipe object, convert it into a reflection object
    static func createReflection(srcRecord: MoneyTransactionRecord?) -> MoneyTransactionReflection {
        // Copy over all the properties
        let amountChange = srcRecord?.amountChange ?? 0

        return .init(title: srcRecord?.title,
                     notes: srcRecord?.notes,
                     amountChange: amountChange as Decimal,
                     category: srcRecord?.category,
                     seller: srcRecord?.seller,
                     date: srcRecord?.date)
    }

    /// Using a reflection object, copy its contents into a coredata record
    func insertReflectionInto(object record: MoneyTransactionRecord) {
        guard let vc = record.managedObjectContext else {
            _ = InSigError.create(
                title: "View context for the transaction was not found to be nil while saving running MoneyTransactionReflection.insertReflectionInto(object:) ",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: record)
            )
            return
        }

        // Insert properties if they were passed in
        record.amountChange = (self.amountChange) as NSDecimalNumber
        record.seller = self.seller
        record.category = self.category
        record.date = self.date
        record.title = self.title
        record.notes = self.notes
    }
}

// MARK: Validation related things
extension MoneyTransactionReflection {
    @Observable()
    class ReflectionValidationResult {
        public var amountChangeErrors: String?
        public var sellerErrors: String?
        public var categoryErrors: String?
        public var titleErrors: String?

        public var hasErrors: Bool {
            return self.amountChangeErrors != nil
                || self.categoryErrors != nil
                || self.titleErrors != nil
        }
    }

    public func revalidate() {
        let newValidationResult = ReflectionValidationResult()

        if self.amountChange == 0 {
            newValidationResult.amountChangeErrors = "Must specify an amount"
        }

        if self.seller == nil {
            newValidationResult.sellerErrors = "Must specify a seller"
        }

        if self.category == nil {
            newValidationResult.categoryErrors = "Must specify a category"
        }

        if self.title.count > 100 {
            newValidationResult.titleErrors = "Title is too long"
        }

        withAnimation {
            self.errors = newValidationResult
        }
    }
}
