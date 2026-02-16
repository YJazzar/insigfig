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
            _ = InSigError.create(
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
            _ = InSigError.create(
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
            _ = InSigError.create(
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
            _ = InSigError.create(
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
            _ = InSigError.create(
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
}

class RecipeValidationError: ObservableObject {
    /// String to show if the title has something wrong with it
    @Published public var titleError: [String] = []

    /// String to show if there's something wrong with the category
    @Published public var categoryError: [String] = []

    /// Ingredient = object where error was found, nil if it's a general error
    @Published public var ingredientErrors: [Int?: [String]] = [:]

    /// Int = index of section where error was found, nil if it's a general error
    @Published public var sectionErrors: [Int?: [String]] = [:]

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
