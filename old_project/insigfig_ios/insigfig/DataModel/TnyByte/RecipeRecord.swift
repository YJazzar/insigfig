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
    // The URLs where all RecipeRecord backup data should be saved to
    private static var folderPath: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    @nonobjc public class func fetchRequest() -> NSFetchRequest<RecipeRecord> {
        return NSFetchRequest<RecipeRecord>(entityName: "RecipeRecord")
    }

    @nonobjc public class func fetchRequestWithSortedNames() -> NSFetchRequest<RecipeRecord> {
        let request = NSFetchRequest<RecipeRecord>(entityName: "RecipeRecord")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false)]
        return request
    }

    @NSManaged public var title: String?
    @NSManaged public var category: CategoryRecord?
    @NSManaged public var ingredients: NSOrderedSet?
    @NSManaged public var sections: NSOrderedSet?
    @NSManaged override public var syncToken: SyncToken?
    @NSManaged public var thumbnail: AssetRecord?
    @NSManaged public var assets: NSOrderedSet?

    override public func didSave() {
//        RecipeBackupManager.saveRecipeBackup(recipe: self)
    }

    override public func onSoftDelete() {
        // Delete the recipe category if needed
        self.category?.softDelete()

        // Delete any necessary ingredients too
        for ingredient in self.ingredients?.array as? [Ingredient] ?? [] {
            ingredient.category?.softDelete()
        }
    }

    override public func onUndoSoftDelete() {
        // Delete the recipe category if needed
        self.category?.undoSoftDelete()

        // Delete any necessary ingredients too
        for ingredient in self.ingredients?.array as? [Ingredient] ?? [] {
            ingredient.category?.undoSoftDelete()
        }
    }

    static func getBackupFolders() -> (URL?, URL?, URL?) {
        let rootFolder = RecipeRecord.folderPath?.appending(component: "Recipes")
        let jsonBackupFolder = rootFolder?.appending(component: "json_backups")
        let mdBackupFolder = rootFolder?.appending(component: "md_backups")

        RecipeRecord.createDirectoryIfNotExists(folderPath: jsonBackupFolder)
        RecipeRecord.createDirectoryIfNotExists(folderPath: mdBackupFolder)

        return (rootFolder, jsonBackupFolder, mdBackupFolder)
    }

    private static func createDirectoryIfNotExists(folderPath: URL?) {
        if let folder = folderPath, !FileManager.default.fileExists(atPath: folder.path) {
            do {
                try FileManager.default.createDirectory(atPath: folder.path, withIntermediateDirectories: true, attributes: nil)
            } catch {
                _ = InSigError.create(
                    title: "Failed to create backup folders in RecipeRecords",
                    msg: "While backing up, we tried to make sure the backup folders actually existed and tried to make them, but something went wrong",
                    inner_err: String(describing: error.localizedDescription)
                )
            }
        }
    }
}
