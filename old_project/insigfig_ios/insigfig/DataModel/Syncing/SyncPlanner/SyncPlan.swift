//
//  SyncPlanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/31/24.
//

import CoreData
import Foundation

public class SyncPlan {
    private(set) var recipeSet: Set<NSManagedObjectID> = []
    private(set) var categorySet: Set<NSManagedObjectID> = []
    private(set) var assetSet: Set<NSManagedObjectID> = []
    private(set) var moneyTrxSet: Set<NSManagedObjectID> = []

    public static func createPlan(backgroundContext vc: NSManagedObjectContext, _ type: SyncDataType) async -> SyncPlan {
        return await vc.perform {
            let syncPlan = SyncPlan()
            switch type {
            case .photos:
                PhotosSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
            case .recipe:
                RecipeSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
            case .moneyTransactions:
                MoneyTrxSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
            case .all:
                RecipeSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
                PhotosSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
                MoneyTrxSyncPlanner.addAffectedRecords(vc: vc, syncPlan: syncPlan)
            }

            return syncPlan
        }
    }

    public func addRecipe(_ record: RecipeRecord) {
        self.recipeSet.insert(record.objectID)
    }

    public func addCategory(_ record: CategoryRecord) {
        self.categorySet.insert(record.objectID)
    }

    public func addAsset(_ record: AssetRecord) {
        self.assetSet.insert(record.objectID)
    }

    public func addMoneyTrx(_ record: MoneyTransactionRecord) {
        self.moneyTrxSet.insert(record.objectID)
    }

    public func getTotalRecordCount() -> Int {
        return self.assetSet.count + self.categorySet.count + self.recipeSet.count + self.moneyTrxSet.count
    }
}

public extension SyncPlan {
    enum SyncDataType: String, Encodable, Decodable {
        case photos
        case recipe
        case moneyTransactions
        case all
    }
}
