//
//  CR_CategoryRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/29/23.
//

import CoreData
import Foundation

struct CR_CategoryRecord: CodableRecordProtocol {
    typealias DestRecord = CategoryRecord

    var name: String
    var descriptor: String
    var syncToken: CR_SyncToken

    // TODO: add thumbnail stuffs

    func mergeToRecord(vc: NSManagedObjectContext, destRecord: CategoryRecord?) -> CategoryRecord {
        let categoryRecord = destRecord ?? CoreDataUtils.fetchRecord(usingRef: self.syncToken.id, usingRequest: CategoryRecord.fetchRequest(), vc)

        // If we found an existing category linked to the token, then merge with the record
        if let categoryRecord {
            self.doMerge(destRecord: categoryRecord)
            // Update the sync token record after the merge to ensure the lastUpdatedAt timestamp is accurate
            let token = self.syncToken.mergeToRecord(vc: vc, destRecord: categoryRecord.syncToken)
            return categoryRecord
        }

        // Otherwise, we need to create a new recipe record
        let token = self.syncToken.mergeToRecord(vc: vc, destRecord: nil)
        let newCategoryRecord = CategoryRecord(context: vc)
        self.doMerge(destRecord: newCategoryRecord)
        newCategoryRecord.setSyncToken(newToken: token)
        return newCategoryRecord
    }

    public static func toCodable(fromRecord: CategoryRecord?) -> CR_CategoryRecord? {
        guard let fromRecord else { return nil }
        guard let categoryName = fromRecord.name else { return nil }
        guard let categoryDescriptor = fromRecord.descriptor else { return nil }
        guard let syncToken = fromRecord.syncToken else { return nil }
        guard let syncToken = CR_SyncToken.toCodable(fromRecord: syncToken) else { return nil }

        return CR_CategoryRecord(
            name: categoryName,
            descriptor: categoryDescriptor,
            syncToken: syncToken)
    }

    private func doMerge(destRecord: CategoryRecord) {
        destRecord.name = self.name
        destRecord.descriptor = self.descriptor
    }
}
