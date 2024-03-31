//
//  SyncPlanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/31/24.
//

import CoreData
import Foundation

public struct SyncRequestPlan {
    var recipeSet: Set<RecipeRecord> = []
    var categorySet: Set<CategoryRecord> = []
    var assetSet: Set<AssetRecord> = []

    private static func createPlan(backgroundContext vc: NSManagedObjectContext, _ type: SyncDataType) -> SyncRequestPlan {
        var syncPlan = SyncRequestPlan()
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

public extension SyncRequestPlan {
    enum SyncDataType: String, Encodable, Decodable {
        case photos
        case recipe
        case all
    }
}
