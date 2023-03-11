//
//  RecipeFunctions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/11/23.
//

import CoreData
import Foundation
import UIKit

class RecipeFunctions {
    private static let logger = LoggerFactory("RecipeFunctions")

    // MARK: Record saving/updating functions

    static func mergeAndInsertInto(
        vc: NSManagedObjectContext,
        record: Recipe,
        title: String? = nil,
        category: CategoryDef? = nil,
        thumbnail: UIImage? = nil,
        ingredients: [Ingredient]? = nil,
        sections: [RecipeSection]? = nil
    ) -> SaveStatus {
        // Insert properties if they were passed in

        if let title {
            record.title = title
        }

        if let thumbnail {
            record.thumbnail = thumbnail.pngData()
        }
        return .noOp
        if let ingredients {
            record.ingredients = NSSet(array: ingredients)
        }
        if let sections {
            record.sections = NSOrderedSet(array: Self.normalizeRecipeSections(sections: sections))
        }
        record.editTimeStamp = Date.now

        // Make sure the correct context is set
        if let category, category.managedObjectContext != nil {
            self.logger.error("A CategoryDef record somehow had no viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A CategoryDef record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
        } else {
            record.category = category
        }

        // Validate the recipe object first
        let validationErrors = Self.validateRecipe(record: record)
        if validationErrors.count == 0 {
            self.logger.debug("Recipe edits passed validation")
        } else {
            self.logger.error("Recipe edits failed validation. Data: \(record)")
            _ = InSigError(
                title: "Validation errors were found while saving edits made in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly. \n\n Recipe data: \(record)",
                inner_err: String(describing: validationErrors)
            )
            return .validationFailed(validationErrors)
        }

        // Now save it if needed
        do {
            if vc.hasChanges {
                try vc.save()
                Self.logger.debug("Recipe data saved: \(record)")
                return .success
            } else {
                Self.logger.debug("Recipe didn't change, nothing to be saved.")
                return .noOp
            }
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

    static func validateRecipe(record: Recipe) -> [RecipeValidationError] {
        var errors: [RecipeValidationError] = []

        // Make sure there's an ingredient object defined
        if let allIngredients = record.ingredients?.allObjects as? [Ingredient] {
            // Make sure both an amount AND a name is populated
            allIngredients.enumerated().forEach { index, ingredient in
                if String.isNullOrEmpty(ingredient.name) {
                    errors.append(.ingredient(index, "Name is empty"))
                }
                if String.isNullOrEmpty(ingredient.amount) {
                    errors.append(.ingredient(index, "Amount is empty"))
                }
            }

        } else {
            errors.append(.ingredient(nil, "At least one ingredient should be added"))
        }

        // Make sure there is at least one section
        if let allSections = record.sections?.array as? [RecipeSection] {
            let allSections = Self.normalizeRecipeSections(sections: allSections)

            // Make sure there is at least one step (for each section)
            allSections.enumerated().forEach { index, section in
                // We can assume none of the steps are null because the sections were normalized0
                if section.steps?.count ?? 0 <= 0 {
                    errors.append(.section(index, "Must contain at least one step"))
                }
            }
        } else {
            errors.append(.section(nil, "At least one section should be added"))
        }

        if record.category == nil {
            errors.append(.category("Must choose a category"))
        }

        return errors
    }

    // MARK: Private helper functions

    private static func normalizeRecipeSections(sections: [RecipeSection]) -> [RecipeSection] {
        // Filter out all steps that don't have anything set to it
        return sections.map { section in
            section.steps?.filtered(using: NSPredicate(format: "instruction != nil"))
            return section
        }
    }
}

enum RecipeValidationError {
    case name(String)
    case category(String)

    /// Int = index of error found, nil if it's a general error
    case ingredient(Int?, String)

    /// Int = index of section where error was found, nil if it's a general error
    case section(Int?, String)
}

enum SaveStatus {
    case success
    case validationFailed([RecipeValidationError])
    case saveFailed(Error)

    /// In case the record had no changes, and nothing was saved
    case noOp
}
