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
    @NSManaged var recipeCategory: RecipeRecord?
    @NSManaged override var syncToken: SyncToken?
}

/// Used as the descriptor in CategoryRecord to indicate the category list of interest
public enum CategoryDescriptors: String {
    // MARK: TnyByte category descriptors
    /// Recipe categories
    case TB_RecipeCategory
    case TB_RecipeIngredient
}
