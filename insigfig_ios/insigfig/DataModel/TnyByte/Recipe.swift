//
//  Recipe.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/3/23.
//

import CoreData
import Foundation

@objc(Recipe)
public class Recipe: SyncableRecord {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Recipe> {
        return NSFetchRequest<Recipe>(entityName: "Recipe")
    }

    @NSManaged public var dateEntered: Date?
    @NSManaged public var editTimeStamp: Date?
    @NSManaged public var title: String?
    @NSManaged public var category: CategoryRecord?
    @NSManaged public var ingredients: NSOrderedSet?
    @NSManaged public var sections: NSOrderedSet?
    @NSManaged override public var syncToken: SyncToken?
    @NSManaged public var thumbnail: TnyByteAsset?
}
