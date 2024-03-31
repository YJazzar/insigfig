//
//  RecipeSyncer.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/17/24.
//

import Combine
import CoreData
import Foundation
import SwiftUI

/// All the public functions that views are expected to call into
class RecipeSyncer {
    public static func addAffectedRecords(vc: NSManagedObjectContext, syncPlan: inout SyncEngine.SyncRequestPlan) async {
        await vc.perform { [weak syncPlan] in
            guard var syncPlan else { return }
            self.getAllRecipes(vc, &syncPlan)
            self.getRecipeCategories(vc, &syncPlan)
            self.getRecipeAssets(vc, &syncPlan)
        }
    }

    private static func getAllRecipes(_ vc: NSManagedObjectContext, _ syncPlan: inout SyncEngine.SyncRequestPlan) {
        // Sync all recipe objects that need syncing
        let allRecipes = CoreDataUtils.wrappedFetchRequest(fetchRequest: RecipeRecord.fetchRequest(), vc: vc)

        for recipeToSync in allRecipes {
            guard let syncToken = recipeToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.recipeSet.insert(recipeToSync)
        }
    }

    private static func getRecipeCategories(_ vc: NSManagedObjectContext, _ syncPlan: inout SyncEngine.SyncRequestPlan) {
        let fetchRequest = CategoryRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "descriptor == %@ OR descriptor == %@",
            CategoryDescriptors.TB_RecipeCategory.rawValue,
            CategoryDescriptors.TB_RecipeIngredient.rawValue
        )

        // Sync all category objects that need syncing
        let allCategories = CoreDataUtils.wrappedFetchRequest(fetchRequest: fetchRequest, vc: vc)
        for categoryToSync in allCategories {
            guard let syncToken = categoryToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.categorySet.insert(categoryToSync)
        }
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private static func getRecipeAssets(_ vc: NSManagedObjectContext, _ syncPlan: inout SyncEngine.SyncRequestPlan) {
        let fetchRequest = AssetRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "rawAssetDescriptor == %@",
            AssetRecordDescriptor.recipeAsset.rawValue
        )

        let allAssets = CoreDataUtils.wrappedFetchRequest(fetchRequest: fetchRequest, vc: vc)

        for assetToSync in allAssets {
            guard let syncToken = assetToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.assetSet.insert(assetToSync)
        }
    }
}
