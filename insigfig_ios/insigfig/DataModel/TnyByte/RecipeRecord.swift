//
//  Recipe.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/3/23.
//

import CoreData
import Foundation

@objc(RecipeRecord)
public class RecipeRecord: SyncableRecord {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<RecipeRecord> {
        return NSFetchRequest<RecipeRecord>(entityName: "RecipeRecord")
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
