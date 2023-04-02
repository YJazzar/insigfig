//
//  RecipeFunctions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/11/23.
//

import CoreData
import Foundation
import Photos
import UIKit

class RecipeFunctions {
    private static let logger = LoggerFactory("RecipeFunctions")

    // MARK: Record saving/reverting functions

    static func revertToReflection(
        vc: NSManagedObjectContext,
        record: Recipe,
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
        record: Recipe,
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
        record.editTimeStamp = Date.now

        // Make sure the correct context is set
        if record.category?.managedObjectContext != vc {
            self.logger.error("A CategoryDef record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A CategoryDef record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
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
            if String.isNullOrEmpty(ingredient.name) {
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

    // MARK: Private helper functions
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

// MARK: RecipeReflection

class RecipeReflection: ObservableObject {
    @Published public var title: String
    @Published public var category: CategoryDef?
    @Published public var sections: [SectionReflection]
    @Published public var ingredients: [IngredientReflection]
    @Published public var thumbnail: TnyByteAssetReflection

    static func createReflection(srcRecipe: Recipe?) -> RecipeReflection {
        // Copy over all the properties
        let title = srcRecipe?.title ?? ""
        let sections = srcRecipe?.sections?.array as? [RecipeSection] ?? nil
        let ingredients = srcRecipe?.ingredients?.array as? [Ingredient] ?? nil
        let category = srcRecipe?.category ?? nil
        let thumbnail = srcRecipe?.thumbnail ?? nil

        return .init(title, category, sections, ingredients, thumbnail)
    }

    init(_ title: String, _ category: CategoryDef?, _ sections: [RecipeSection]?, _ ingredients: [Ingredient]?, _ thumbnail: TnyByteAsset?) {
        self.title = title
        self.category = category
        self.sections = sections?.map { SectionReflection(coreDataSection: $0) } ?? [SectionReflection()]
        self.ingredients = ingredients?.map { IngredientReflection(coreDataIngredient: $0) } ?? [IngredientReflection()]
        self.thumbnail = TnyByteAssetReflection(coreDataAsset: thumbnail)
    }

    public class TnyByteAssetReflection: ObservableObject {
        @Published public var filePath: URL? // When we load the image, we don't know what folder it will be in, so we store the URL. (It should get translated into fileName in the saving workflow)
        @Published public var fileName: String? // What will actually be stored in the core data object
        @Published public var imageData: UIImage?
        public var type: TnyByteAssetType = .image
        public var originalAsset: TnyByteAsset?
        public var shouldDeleteOldAsset: Bool = false

        init(coreDataAsset: TnyByteAsset?) {
            self.fileName = coreDataAsset?.fileName
            self.filePath = nil
            self.originalAsset = coreDataAsset

            if let asset = coreDataAsset, asset.fileName != nil {
                if let data = TnyByteAsset.getAssetData(asset: asset) {
                    self.imageData = UIImage(data: data)
                }
            }
        }

        /// Given a PHAsset, loads the file path, then calls a function to load the actual image for display
        public func setThumbnail(withAsset asset: PHAsset) {
            guard case .image = asset.mediaType else {
                return
            }

            // Mark the old object to be cleared
            self.removeThumbnail()

            PhotoUtils.getImageURL(asset: asset) { filePathFound in
                self.filePath = filePathFound
            }
            self.loadImageData(asset: asset)
        }

        /// Loads the image data
        private func loadImageData(asset: PHAsset) {
            let manager = PHImageManager.default()
            let option = PHImageRequestOptions()
            option.isSynchronous = true
            option.version = .original
            manager.requestImage(
                for: asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: option,
                resultHandler: { result, _ in
                    self.imageData = result
                }
            )
        }

        /// When we're saving the reflection object, this function is used to translate the reflection into an asset using the correct
        /// APIs to make sure files get saved properly
        public func createTnyByteAsset(vc: NSManagedObjectContext) -> TnyByteAsset? {
            // Check if the old object should be deleted:
            if self.shouldDeleteOldAsset {
                self.deleteOldAsset()
            }

            // Check if the fileName didn't change and there is no filePath defined
            // (we check for filePath being defined, bc if it's defined, then it means the user wants to change the image)
            if let orgAsset = self.originalAsset,
               let fileName = orgAsset.fileName,
               fileName == self.fileName,
               self.filePath == nil,
               !self.shouldDeleteOldAsset
            {
                return orgAsset
            }

            // Otherwise, we should create a new asset object
            if let filePath = self.filePath {
                let newAsset = TnyByteAsset.createNewAsset(withURL: filePath, vc: vc)
                return newAsset
            }

            return nil
        }

        public func removeThumbnail() {
            self.imageData = nil

            // Make sure there actually is something to mark as deleted
            guard let originalAsset = self.originalAsset, let name = originalAsset.fileName
            else {
                // Otherwise just clearing out the fields does the job (ex workflow: user adds new image, but removes it before saving it
                self.fileName = nil
                self.filePath = nil 
                return
            }

            self.shouldDeleteOldAsset = true
        }

        private func deleteOldAsset() {
            if let originalAsset = self.originalAsset {
                TnyByteAsset.deleteAsset(assetToClear: originalAsset)
            }
        }

        private func load(withUrl url: String) -> UIImage? {
            let fileURL = FileManager.default.urls(for: .applicationDirectory, in: .userDomainMask).first!.appendingPathComponent(url)
            do {
                let imageData = try Data(contentsOf: fileURL)
                return UIImage(data: imageData)
            } catch {
                print("Error loading image : \(error)")
            }
            return nil
        }

        public enum RequestStatus {
            case initialized
            case loading
            case finishedLoading
        }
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
        record.thumbnail = self.thumbnail.createTnyByteAsset(vc: vc)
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
