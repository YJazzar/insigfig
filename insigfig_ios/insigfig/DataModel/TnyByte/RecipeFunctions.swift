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

    static func mergeAndValidate(
        vc: NSManagedObjectContext,
        record: Recipe,
        reflection: RecipeReflection
    ) -> [RecipeValidationError] {
        let record = reflection.insertReflectionInto(object: record)
        record.editTimeStamp = Date.now
        return Self.validateRecipe(record: record)
    }

    static func mergeAndInsertInto(
        vc: NSManagedObjectContext,
        record: Recipe,
        reflection: RecipeReflection,
        skipValidation: Bool = false
    ) -> SaveStatus {
        // Validate the recipe object first
        let validationErrors = Self.mergeAndValidate(vc: vc, record: record, reflection: reflection)

        // Make sure the correct context is set
        if record.category?.managedObjectContext != vc {
            self.logger.error("A CategoryDef record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A CategoryDef record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
            return .validationFailed([.name("No context set for category record")])
        }
        if record.managedObjectContext != vc {
            self.logger.error("A Recipe record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A Recipe record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
            return .validationFailed([.name("No context set for recipe record")])
        }

        if !skipValidation, validationErrors.count == 0 {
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

    static func validateRecipe(record: Recipe) -> [RecipeValidationError] {
        var errors: [RecipeValidationError] = []

        // Make sure there's an ingredient object defined
        if let allIngredients = record.ingredients?.array as? [Ingredient] {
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

    // MARK: Helper functions

    /// Given the validation errors (created by the validateRecipe function),
    /// this function will retrieve all the Ingredient related errors in a nice map.
    /// For any general errors relating to ingredients (ie. the error isn't due to a specific ingredient row), the
    /// key to that error will be nil and can be accessed by: `let ingredientSectionError = returnedMap[nil]`
    static func getIngredientErrorMap(errors: [RecipeValidationError]) -> [Int?: String] {
        var ingredientErrorMap: [Int?: String] = [:]
        for errorType in errors {
            if case .ingredient(let index, let errorString) = errorType {
                if let index {
                    ingredientErrorMap[index] = Self.appendStrings(ingredientErrorMap[index], errorString)
                } else {
                    ingredientErrorMap[nil] = Self.appendStrings(ingredientErrorMap[nil], errorString)
                }
            }
        }

        return ingredientErrorMap
    }

    static func getSectionError(errors: [RecipeValidationError], forSection sectionIndex: Int) -> String {
        var errorTexts: [String] = []
        for errorType in errors {
            if case .section(let index, let errorString) = errorType {
                if let index, index == sectionIndex {
                    errorTexts.append(errorString)
                }
            }
        }

        return errorTexts.joined(separator: ", ")
    }

    static func appendStrings(_ one: String?, _ two: String?) -> String {
        // Append any other errors that related
        var joinedString: [String] = []
        if let one {
            joinedString.append(one)
        }
        if let two {
            joinedString.append(two)
        }
        return joinedString.joined(separator: ", ")
    }

    static func normalizeRecipeSections(sections: [RecipeSection]) -> [RecipeSection] {
        // Filter out all steps that don't have anything set to it
        return sections.map { section in
            section.steps = section.steps?.filtered(using: NSPredicate(format: "instruction != nil AND instruction != ''"))
            return section
        }
    }

    // MARK: Private helper functions
}

enum RecipeValidationError {
    case name(String)
    case category(String)

    /// Ingredient = object where error was found, nil if it's a general error
    case ingredient(Int?, String)

    /// Int = index of section where error was found, nil if it's a general error
    case section(Int?, String)
}

enum SaveStatus {
    case success
    case validationFailed([RecipeValidationError])
    case saveFailed(Error)
}

// MARK: RecipeReflection

class RecipeReflection: ObservableObject {
    @Published public var title: String
    @Published public var category: CategoryDef?
    @Published public var sections: [SectionReflection]
    @Published public var ingredients: [IngredientReflection]
    @Published public var thumbnail: UIImage?

    static func createReflection(srcRecipe: Recipe?) -> RecipeReflection {
        // Copy over all the properties
        let title = srcRecipe?.title ?? ""
        let sections = srcRecipe?.sections?.array as? [RecipeSection] ?? []
        let ingredients = srcRecipe?.ingredients?.array as? [Ingredient] ?? []
        let category = srcRecipe?.category ?? nil

        // ... and the image if it exists
        var thumbnail: UIImage?
        if let img = srcRecipe?.thumbnail {
            thumbnail = UIImage(data: img)
        }

        return .init(title, category, sections, ingredients, thumbnail)
    }

    init(_ title: String, _ category: CategoryDef?, _ sections: [RecipeSection], _ ingredients: [Ingredient], _ thumbnail: UIImage?) {
        self.title = title
        self.category = category
        self.sections = sections.map { SectionReflection(coreDataSection: $0) }
        self.ingredients = ingredients.map { IngredientReflection(coreDataIngredient: $0) }
        self.thumbnail = thumbnail
    }

    // MARK: IngredientReflection

    public struct IngredientReflection: Hashable {
        public var amount: String
        public var name: String
        public let stableId: String

        init(coreDataIngredient: Ingredient? = nil) {
            self.amount = coreDataIngredient?.amount ?? ""
            self.name = coreDataIngredient?.name ?? ""
            self.stableId = UUID().uuidString
        }
    }

    // MARK: SectionReflection

    public class SectionReflection: ObservableObject {
        @Published public var title: String
        @Published public var steps: [StepReflection]
        public let stableId: String

        init(coreDataSection: RecipeSection? = nil) {
            self.title = coreDataSection?.title ?? ""
            self.steps = (coreDataSection?.steps?.array as? [RecipeStep] ?? []).map { StepReflection(instruction: $0.instruction ?? "") }
            self.stableId = UUID().uuidString
        }
    }

    // MARK: StepReflection

    public struct StepReflection {
        public var instruction: String
        public let stableId: String = UUID().uuidString
    }

    // MARK: Helper functions to convert Reflection <-> CoreData model

    func insertReflectionInto(object record: Recipe) -> Recipe {
        guard let vc = record.managedObjectContext else {
            _ = InSigError(
                title: "View context for the recipe was not found to be nil while saving running RecipeReflection.insertReflectionInto() ",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: record)
            )
            return record
        }

        // Clear all the old section and ingredient objects
        record.sections?.forEach {
            if let section = $0 as? RecipeSection {
                vc.delete(section)
            }
        }
        record.ingredients?.forEach {
            if let ingredient = $0 as? Ingredient {
                vc.delete(ingredient)
            }
        }

        // Insert properties if they were passed in
        record.title = self.title
        record.category = self.category
        record.thumbnail = self.thumbnail?.pngData()
        record.ingredients = NSOrderedSet(array: self.getCoreDataIngredients(vc: vc))
        record.sections = NSOrderedSet(array: self.getCoreDataSections(vc: vc))

        return record
    }

    /// Converts the reflected array [SectionReflection] to a legit [RecipeSection]
    private func getCoreDataSections(vc: NSManagedObjectContext) -> [RecipeSection] {
        // For each section...
        return self.sections.map { reflectedSection in
            // Create a new section object
            let constructedSection = RecipeSection(context: vc)
            constructedSection.title = reflectedSection.title

            // For each step within the section...
            constructedSection.steps = NSOrderedSet(array: reflectedSection.steps.map { reflectedStep in
                // Create a new step object
                let constructedStep = RecipeStep(context: vc)
                constructedStep.instruction = reflectedStep.instruction
                return constructedStep
            })

            return constructedSection
        }
    }

    private func getCoreDataIngredients(vc: NSManagedObjectContext) -> [Ingredient] {
        // For each ingredient...
        return self.ingredients.map { reflectedIngredient in
            // Create a new ingredient object
            let constructedIngredient = Ingredient(context: vc)
            constructedIngredient.amount = reflectedIngredient.amount
            constructedIngredient.name = reflectedIngredient.name
            return constructedIngredient
        }
    }
}
