//
//  CategoryRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/5/23.
//

import CoreData
import Foundation

@objc(CategoryRecord)
public class CategoryRecord: SyncableRecord {
    @nonobjc class func fetchRequest() -> NSFetchRequest<CategoryRecord> {
        return NSFetchRequest<CategoryRecord>(entityName: "CategoryRecord")
    }

    @NSManaged var descriptor: String?
    @NSManaged var name: String?
    @NSManaged override var syncToken: SyncToken?

    /// Contains all the recipes that're using this category object. Type is `[RecipeRecord]?`
    @NSManaged var referencedByRecipes: NSOrderedSet?
    /// Contains all the ingredient objects that reference this category. Type is `[Ingredient]?`
    @NSManaged var referencedByIngredients: NSOrderedSet?

    override public func canSoftDelete() -> Bool {
        // Check that the category is not being used by a non-soft-deleted-recipe as an ingredient
        for ingredient in self.referencedByIngredients?.array as? [Ingredient] ?? [] {
            if ingredient.recipe?.isSoftDeleted() == false {
                print("Not deleting category '\(String(describing: self.name))' as it's being used by an ingredient in a recipe that is not yet deleted")
                return false
            }
        }

        // Check that the category is not being used by a non-soft-deleted-recipe as a recipe category
        for recipe in self.referencedByRecipes?.array as? [RecipeRecord] ?? [] {
            if recipe.isSoftDeleted() == false {
                print("Not deleting category '\(String(describing: self.name))' as it's being used by a recipe that is not yet delete")
                return false
            }
        }

        return true
    }
}

/// Used as the descriptor in CategoryRecord to indicate the category list of interest
public enum CategoryDescriptors: String {
    // MARK: TnyByte descriptors
    /// Recipe categories
    case TB_RecipeCategory
    case TB_RecipeIngredient

    // MARK: TnyWallet descriptors
    case TW_MoneyTransaction
    case TW_StoreList
}
