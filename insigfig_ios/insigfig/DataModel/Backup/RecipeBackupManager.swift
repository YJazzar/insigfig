//
//  RecipeBackupManager.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import CoreData
import Foundation
import MarkdownKit
import Photos
import UIKit

class RecipeBackupManager {
    private static let logger = LoggerFactory("RecipeBackupManager")

    // MARK: Recipe backup creation

    /// Given a recipe, handles creating all the backups needed (text, md, and json)
    static func saveRecipeBackup(recipe: RecipeRecord) {
        let (rootFolder, jsonBackupFolder, mdBackupFolder) = RecipeRecord.getBackupFolders()
        let fileName = "[" + DateUtils.filePathFriendlyDate(Date.now) + "] " + (recipe.title ?? "<No title>")

        let jsonBackupFile = jsonBackupFolder?.appending(component: fileName + ".json")
        RecipeBackupManager.createJsonBackup(recipe: recipe, filePath: jsonBackupFile)

        // Generate the contents for the backup and the main output file
        let textContents = RecipeBackupManager.createTextBackupContents(recipe: recipe) // .data(using: .utf8)

        let markdown = MarkdownParser.standard.parse(textContents)
        let html = HtmlGenerator.standard.generate(doc: markdown)

        // Write the backup file
        let mdBackupFile = mdBackupFolder?.appending(component: fileName + ".md")
        if let path = mdBackupFile?.path, FileManager.default.createFile(atPath: path, contents: textContents.data(using: .utf8), attributes: nil) {
            self.logger.info("Recipe MD backup created successfully.")
        } else {
            _ = InSigError.create(
                title: "Failed to save a backup in RecipeEditor",
                msg: "The recipe was for some reason probably not able to successfully be encoded into JSON"
            )
        }

        // Write the main backup file
        let mainBackupFileName = (recipe.title ?? "<No title>") + ".html"
        let mdFile = rootFolder?.appending(component: mainBackupFileName)
        if let path = mdFile?.path, FileManager.default.createFile(atPath: path, contents: html.data(using: .utf8), attributes: nil) {
            self.logger.info("Recipe html backup created successfully.")
        } else {
            _ = InSigError.create(
                title: "Failed to save a backup in RecipeEditor",
                msg: "The recipe was for some reason probably not able to successfully be encoded into JSON"
            )
        }
    }

    private static func createTextBackupContents(recipe: RecipeRecord) -> String {
        var fileOutput: [String] = []

        fileOutput.append("# " + (recipe.title ?? "<No Title>"))
        fileOutput.append("## " + (recipe.category?.name ?? "## <No Category>"))
        fileOutput.append("\n---\n")

        fileOutput.append("## Ingredients")
        for ingredient in recipe.ingredients?.array as? [Ingredient] ?? [] {
            fileOutput.append("- \(ingredient.amount ?? "<No Amount>"): \(ingredient.category?.name ?? "<No Category>")")
        }
        fileOutput.append("\n---\n")

        fileOutput.append("## Instructions")
        for section in recipe.sections?.array as? [RecipeSection] ?? [] {
            if let sectionTitle = section.title {
                fileOutput.append("### \(sectionTitle)")
            }
            let stepsArr = section.steps?.array as? [RecipeStep] ?? []
            for (index, step) in zip(stepsArr.indices, stepsArr) {
                fileOutput.append("\(index). \(step.instruction ?? "<No Instruction>")")
            }
            fileOutput.append("\n")
        }

        return fileOutput.joined(separator: "\n")
    }

    private static func createJsonBackup(recipe: RecipeRecord, filePath: URL?) {
        // First create a JSON backup since it's the easiest
        let jsonEncoder = ServerConnection.createEncoder()
        do {
            let jsonData = try jsonEncoder.encode(CR_RecipeRecord.toCodable(fromRecord: recipe))
            guard let jsonBackupFilePath = filePath?.path else {
                throw RecipeBackupError.jsonBackup_NilFilePath
            }

            // Write the file
            if FileManager.default.createFile(atPath: jsonBackupFilePath, contents: jsonData, attributes: nil) {
                self.logger.info("Recipe JSON backup created successfully.")
            } else {
                throw RecipeBackupError.jsonBackup_FileNotCreated
            }

        } catch {
            Self.logger.error("Could not backup a recipe that was just saved!")
            _ = InSigError.create(
                title: "Failed to save a backup in RecipeEditor",
                msg: "The recipe was for some reason probably not able to successfully be encoded into JSON",
                inner_err: String(describing: error.localizedDescription)
            )
        }
    }
}

enum RecipeBackupError: String, Error {
    case jsonBackup_NilFilePath
    case jsonBackup_FileNotCreated
}
