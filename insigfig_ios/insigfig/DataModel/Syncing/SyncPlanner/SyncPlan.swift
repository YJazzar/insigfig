//
//  SyncPlanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/31/24.
//

import CoreData
import Foundation

public struct SyncPlan {
    var recipeSet: Set<RecipeRecord> = []
    var categorySet: Set<CategoryRecord> = []
    var assetSet: Set<AssetRecord> = []

    public static func createPlan(backgroundContext vc: NSManagedObjectContext, _ type: SyncDataType) async -> SyncPlan {
        return await vc.perform {
            var syncPlan = SyncPlan()
            switch type {
            case .photos:
                PhotosSyncPlanner.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
            case .recipe:
                RecipeSyncPlanner.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
            case .all:
                RecipeSyncPlanner.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
                PhotosSyncPlanner.addAffectedRecords(vc: vc, syncPlan: &syncPlan)
            }

            return syncPlan
        }
    }
}

public extension SyncPlan {
    enum SyncDataType: String, Encodable, Decodable {
        case photos
        case recipe
        case all
    }
}
