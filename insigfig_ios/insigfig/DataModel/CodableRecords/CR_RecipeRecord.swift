//
//  CR_RecipeRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/29/23.
//

import CoreData
import Foundation

struct CR_RecipeRecord: CodableRecordProtocol {
    typealias DestRecord = RecipeRecord

    var title: String?
    var thumbnail: SyncTokenRef?
    var assets: [SyncTokenRef]
    var category: SyncTokenRef?
    var ingredients: [CR_Ingredient]
    var sections: [CR_RecipeSection]
    var syncToken: CR_SyncToken

    // TODO: add thumbnail stuffs

    /// Create/merge into Recipe Records. It's expected that all the category records have been processed at this point
    /// (otherwise ref lookups will fail silently)
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> RecipeRecord {
        let destRecord: RecipeRecord? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let recipeRecord = destRecord ?? CoreDataUtils.fetchRecord(vc, usingRef: self.syncToken.id, usingRequest: RecipeRecord.fetchRequest())

        // If we found an existing recipe linked to the token, then merge with the record
        if let recipeRecord {
            self.doMerge(vc: vc, destRecord: recipeRecord)
            // Update the sync token record after the merge to ensure the lastUpdatedAt timestamp is accurate
            _ = self.syncToken.mergeToRecord(vc: vc, destRecordId: recipeRecord.syncToken?.objectID)
            return recipeRecord
        }

        // Otherwise, we need to create a new recipe record
        let newRecipeRecord = RecipeRecord(context: vc)
        let token = self.syncToken.mergeToRecord(vc: vc, destRecordId: nil)
        self.doMerge(vc: vc, destRecord: newRecipeRecord)
        newRecipeRecord.setSyncToken(newToken: token)
        return newRecipeRecord
    }

    static func toCodable(fromRecord: RecipeRecord?) -> CR_RecipeRecord? {
        guard let fromRecord else { return nil }
        let ingredients = fromRecord.ingredients?.array as? [Ingredient] ?? []
        let assets = fromRecord.assets?.array as? [AssetRecord] ?? []
        let sections = fromRecord.sections?.array as? [RecipeSection] ?? []

        assert(fromRecord.syncToken != nil, "We always expect a RecipeRecord to have a sync token, even if it was recently created")
        guard let cr_token = CR_SyncToken.toCodable(fromRecord: fromRecord.syncToken) else { return nil }

        return CR_RecipeRecord(
            title: fromRecord.title,
            thumbnail: fromRecord.thumbnail?.syncToken?.tokenRef,
            assets: assets.compactMap { $0.syncToken?.tokenRef },
            category: fromRecord.category?.syncToken?.tokenRef,
            ingredients: ingredients.compactMap { CR_Ingredient.toCodable(fromRecord: $0) },
            sections: sections.compactMap { CR_RecipeSection.toCodable(fromRecord: $0) },
            syncToken: cr_token)
    }

    private func doMerge(vc: NSManagedObjectContext, destRecord: RecipeRecord) {
        // Clear out the old ingredients and sections
        destRecord.ingredients?.forEach {
            if let ingredientToDelete = $0 as? Ingredient {
                vc.delete(ingredientToDelete)
            }
        }
        destRecord.sections?.forEach {
            if let sectionToDelete = $0 as? RecipeSection {
                vc.delete(sectionToDelete)
            }
        }

        destRecord.title = self.title
        destRecord.ingredients = NSOrderedSet(array: self.ingredients.compactMap { $0.mergeToRecord(vc: vc, destRecordId: nil) })
        destRecord.sections = NSOrderedSet(array: self.sections.compactMap { $0.mergeToRecord(vc: vc, destRecordId: nil) })

        if let categoryRef = self.category {
            // Look up the category based on the ref
            let categoryRecord = CoreDataUtils.fetchRecord(vc, usingRef: categoryRef, usingRequest: CategoryRecord.fetchRequest())
            destRecord.category = categoryRecord
        }

        // Add the thumbnail data
        if let thumbnailRef = self.thumbnail {
            // Look up the asset based on the ref
            let assetRecord = CoreDataUtils.fetchRecord(vc, usingRef: thumbnailRef, usingRequest: AssetRecord.fetchRequest())
            destRecord.thumbnail = assetRecord
        }

        // Add all the asset records
        let assetRecords = self.assets.compactMap { assetRef in
            CoreDataUtils.fetchRecord(vc, usingRef: assetRef, usingRequest: AssetRecord.fetchRequest())
        }
        destRecord.assets = NSOrderedSet(array: assetRecords)
    }
}

struct CR_Ingredient: CodableRecordProtocol {
    typealias DestRecord = Ingredient

    var amount: String?
    var category: SyncTokenRef?

    /// Unless a destRecord is specified, this merge implementation will always create a new Ingredient record
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> Ingredient {
        let destRecord: Ingredient? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let ingredient = destRecord ?? Ingredient(context: vc)

        ingredient.amount = self.amount
        if let categoryRef = self.category {
            // Look up the category based on the ref
//            ingredient.category = CoreDataUtils.fetchSyncToken(vc, usingRef: categoryRef).parentCategory
            let categoryRecord = CoreDataUtils.fetchRecord(vc, usingRef: categoryRef, usingRequest: CategoryRecord.fetchRequest())
            ingredient.category = categoryRecord
        }
        return ingredient
    }

    static func toCodable(fromRecord: Ingredient?) -> CR_Ingredient? {
        guard let fromRecord else { return nil }

        return CR_Ingredient(
            amount: fromRecord.amount,
            category: fromRecord.category?.syncToken?.tokenRef)
    }
}

struct CR_RecipeSection: CodableRecordProtocol {
    typealias DestRecord = RecipeSection

    var title: String?
    var steps: [CR_RecipeStep]

    /// Unless a destRecord is specified, this merge implementation will always create a new RecipeSection record
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> RecipeSection {
        let destRecord: RecipeSection? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let sectionRecord = destRecord ?? RecipeSection(context: vc)

        // Clear out old steps if necessary
        if let steps = sectionRecord.steps?.array as? [RecipeStep] {
            steps.forEach { vc.delete($0) }
        }

        sectionRecord.title = self.title
        sectionRecord.steps = NSOrderedSet(array: self.steps.compactMap { $0.mergeToRecord(vc: vc, destRecordId: nil) })
        return sectionRecord
    }

    static func toCodable(fromRecord: RecipeSection?) -> CR_RecipeSection? {
        guard let fromRecord else { return nil }

        let stepsRecords = fromRecord.steps?.array as? [RecipeStep] ?? []
        return CR_RecipeSection(
            title: fromRecord.title,
            steps: stepsRecords.compactMap { CR_RecipeStep.toCodable(fromRecord: $0) })
    }
}

struct CR_RecipeStep: CodableRecordProtocol {
    typealias DestRecord = RecipeStep

    var instruction: String?

    /// Unless a destRecord is specified, this merge implementation will always create a new RecipeStep record
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> RecipeStep {
        let destRecord: RecipeStep? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let stepRecord = destRecord ?? RecipeStep(context: vc)
        stepRecord.instruction = self.instruction
        return stepRecord
    }

    static func toCodable(fromRecord: RecipeStep?) -> CR_RecipeStep? {
        guard let fromRecord else { return nil }

        return CR_RecipeStep(instruction: fromRecord.instruction)
    }
}
