//
//  RecipeFunctions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/11/23.
//

import CoreData
import Foundation
import MarkdownKit
import Photos
import UIKit

class RecipeFunctions {
    private static let logger = LoggerFactory("RecipeFunctions")

    // MARK: Record saving/reverting functions

    static func revertToReflection(
        vc: NSManagedObjectContext,
        record: RecipeRecord,
        oldReflection: RecipeReflection
    ) -> RecipeSaveStatus {
        let record = oldReflection.insertReflectionInto(object: record)

        do {
            try vc.save()
            Self.logger.debug("Recipe data saved: \(record)")
            return .success

        } catch {
            Self.logger.error("Could not save the recipe being edited.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: error.localizedDescription)
            )
            return .saveFailed(error)
        }
    }

    static func mergeAndInsertInto(
        vc: NSManagedObjectContext,
        record: RecipeRecord,
        reflection: RecipeReflection
    ) -> RecipeSaveStatus {
        // Validate the recipe object first
        let validationErrors = RecipeFunctions.validateRecipe(reflection: reflection)

        if !validationErrors.hasErrors {
            self.logger.debug("Recipe edits passed validation")
        } else {
            self.logger.error("Recipe edits failed validation. Data: \(record)")
            self.logger.error("Validation errors: \(validationErrors)")
            _ = InSigError(
                title: "Validation errors were found while saving edits made in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly. \n\n Recipe data: \(record)",
                inner_err: String(describing: validationErrors)
            )
            return .validationFailed(validationErrors)
        }

        let record = reflection.insertReflectionInto(object: record)

        // Make sure the correct context is set
        if record.category?.managedObjectContext != vc {
            self.logger.error("A CategoryRecord record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A CategoryRecord record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
            let error = RecipeValidationError()
            error.categoryError.append("No context set for category record")
            return .validationFailed(error)
        }
        if record.managedObjectContext != vc {
            self.logger.error("A Recipe record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A Recipe record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
            let error = RecipeValidationError()
            error.titleError.append("No context set for recipe record")
            return .validationFailed(error)
        }

        // Now save it if needed
        do {
            try vc.save()
            Self.logger.debug("Recipe data saved: \(record)")
            return .success

        } catch {
            Self.logger.error("Could not save the recipe being edited.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: error.localizedDescription)
            )
            return .saveFailed(error)
        }
    }

    // MARK: Validation functions

    static func validateRecipe(reflection: RecipeReflection) -> RecipeValidationError {
        let errors: RecipeValidationError = .init()

        // Make sure there is a title
        if reflection.title.isEmpty {
            errors.titleError.append("Must have a title")
        }

        // Make sure there are some ingredients
        if reflection.ingredients.isEmpty {
            errors.appendIngredient(index: nil, message: "At least one ingredient should be added")
        }
        for (index, ingredient) in zip(reflection.ingredients.indices, reflection.ingredients) {
            // Make sure both an amount AND a name is populated
            if ingredient.category == nil {
                errors.appendIngredient(index: index, message: "Name is empty")
            }
            if String.isNullOrEmpty(ingredient.amount) {
                errors.appendIngredient(index: index, message: "Amount is empty")
            }
        }

        // Make sure there is at least one section
        if reflection.sections.isEmpty {
            errors.appendSection(index: nil, message: "At least one section should be added")
        }
        for (index, section) in zip(reflection.sections.indices, reflection.sections) {
            // Make sure both an amount AND a name is populated
            // We can assume none of the steps are null because the sections were normalized0
            if section.steps.isEmpty {
                errors.appendSection(index: index, message: "Must contain at least one step")
            }
        }

        if reflection.category == nil {
            errors.categoryError.append("Must choose a category")
        }

        return errors
    }

    static func normalizeRecipeSections(sections: [RecipeSection]) -> [RecipeSection] {
        // Filter out all steps that don't have anything set to it
        return sections.map { section in
            section.steps = section.steps?.filtered(using: NSPredicate(format: "instruction != nil AND instruction != ''"))
            return section
        }
    }

    // MARK: Recipe backup creation
    static func saveRecipeBackup(recipe: RecipeRecord) {
        let (rootFolder, jsonBackupFolder, mdBackupFolder) = RecipeRecord.getBackupFolders()
        let fileName = "[" + DateUtils.filePathFriendlyDate(Date.now) + "] " + (recipe.title ?? "<No title>")

        let jsonBackupFile = jsonBackupFolder?.appending(component: fileName + ".json")
        RecipeFunctions.createJsonBackup(recipe: recipe, filePath: jsonBackupFile)

        // Generate the contents for the backup and the main output file
        var textContents = RecipeFunctions.createTextBackupContents(recipe: recipe) // .data(using: .utf8)

        let markdown = MarkdownParser.standard.parse(textContents)
        print(markdown)
        let html = HtmlGenerator.standard.generate(doc: markdown)

        // Write the backup file
        let mdBackupFile = mdBackupFolder?.appending(component: fileName + ".md")
        if let path = mdBackupFile?.path, FileManager.default.createFile(atPath: path, contents: textContents.data(using: .utf8), attributes: nil) {
            self.logger.info("Recipe text backup created successfully.")
        } else {
            _ = InSigError(
                title: "Failed to save a backup in RecipeEditor",
                msg: "The recipe was for some reason probably not able to successfully be encoded into JSON"
            )
        }

        // Write the main backup file
        let mainBackupFileName = (recipe.title ?? "<No title>") + ".html"
        let mdFile = rootFolder?.appending(component: mainBackupFileName)
        if let path = mdFile?.path, FileManager.default.createFile(atPath: path, contents: html.data(using: .utf8), attributes: nil) {
            self.logger.info("Recipe text backup created successfully.")
        } else {
            _ = InSigError(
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
        let jsonEncoder = Server.encoder
        do {
            let jsonData = try jsonEncoder.encode(recipe)
            guard let jsonBackupFilePath = filePath?.path else {
                throw RecipeBackupError.JsonBackup_NilFilePath
            }

            // Write the file
            if FileManager.default.createFile(atPath: jsonBackupFilePath, contents: jsonData, attributes: nil) {
                self.logger.info("Recipe JSON backup created successfully.")
            } else {
                throw RecipeBackupError.JsonBackup_FileNotCreated
            }

        } catch {
            Self.logger.error("Could not backup a recipe that was just saved!")
            _ = InSigError(
                title: "Failed to save a backup in RecipeEditor",
                msg: "The recipe was for some reason probably not able to successfully be encoded into JSON",
                inner_err: String(describing: error.localizedDescription)
            )
        }
    }
}

class RecipeValidationError {
    /// String to show if the title has something wrong with it
    public var titleError: [String] = []

    /// String to show if there's something wrong with the category
    public var categoryError: [String] = []

    /// Ingredient = object where error was found, nil if it's a general error
    public var ingredientErrors: [Int?: [String]] = [:]

    /// Int = index of section where error was found, nil if it's a general error
    public var sectionErrors: [Int?: [String]] = [:]

    /// Computed value for determining if the object has any outstanding validation errors
    public var hasErrors: Bool {
        if !self.titleError.isEmpty { return true }
        if !self.categoryError.isEmpty { return true }
        if !self.ingredientErrors.isEmpty { return true }
        if !self.sectionErrors.isEmpty { return true }
        return false
    }

    public func appendIngredient(index: Int?, message: String) {
        if self.ingredientErrors[index] == nil {
            self.ingredientErrors[index] = []
        }

        self.ingredientErrors[index]?.append(message)
    }

    public func appendSection(index: Int?, message: String) {
        if self.sectionErrors[index] == nil {
            self.sectionErrors[index] = []
        }

        self.sectionErrors[index]?.append(message)
    }
}

enum RecipeSaveStatus {
    case success
    case validationFailed(RecipeValidationError)
    case saveFailed(Error)
}

enum RecipeBackupError: String, Error {
    case JsonBackup_NilFilePath
    case JsonBackup_FileNotCreated
}
