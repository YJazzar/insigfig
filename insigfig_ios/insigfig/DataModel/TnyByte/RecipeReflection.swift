//
//  RecipeReflection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/2/23.
//

import CoreData
import Foundation
import Photos
import UIKit

// MARK: RecipeReflection

class RecipeReflection: ObservableObject {
    @Published public var title: String
    @Published public var category: CategoryRecord?
    @Published public var sections: [SectionReflection]
    @Published public var ingredients: [IngredientReflection]
    @Published public var thumbnail: AssetRecordReflection
    @Published public var assets: [AssetRecordReflection] // Other media images

    /// Using a core data recipe object, convert it into a reflection object
    static func createReflection(srcRecipe: RecipeRecord?) -> RecipeReflection {
        // Copy over all the properties
        let title = srcRecipe?.title ?? ""
        let sections = srcRecipe?.sections?.array as? [RecipeSection] ?? nil
        let ingredients = srcRecipe?.ingredients?.array as? [Ingredient] ?? nil
        let category = srcRecipe?.category ?? nil
        let thumbnail = srcRecipe?.thumbnail ?? nil
        let assets = srcRecipe?.assets?.array as? [AssetRecord] ?? nil

        return .init(title, category, sections, ingredients, thumbnail, assets)
    }

    init(_ title: String, _ category: CategoryRecord?, _ sections: [RecipeSection]?, _ ingredients: [Ingredient]?, _ thumbnail: AssetRecord?, _ assets: [AssetRecord]?) {
        self.title = title
        self.category = category
        self.sections = sections?.map { SectionReflection(coreDataSection: $0) } ?? [SectionReflection()]
        self.ingredients = ingredients?.map { IngredientReflection(coreDataIngredient: $0) } ?? [IngredientReflection()]
        self.thumbnail = AssetRecordReflection(coreDataAsset: thumbnail)
        self.assets = assets?.map { AssetRecordReflection(coreDataAsset: $0) } ?? []
    }

    public class AssetRecordReflection: ObservableObject {
        @Published public var filePath: URL? // When we load the image, we don't know what folder it will be in, so we store the URL. (It should get translated into fileName in the saving workflow)
        @Published public var fileName: URL? // What will actually be stored in the core data object
        @Published public var imageData: UIImage?
        @Published public var caption: String
        @Published public var isEmpty: Bool = true // When an a new reflection object gets created and then deleted without it ever making it into the persistent store
        public var shouldDeleteOldAsset: Bool = false
        public var type: AssetRecordType = .image
        public var originalAsset: AssetRecord?
        public let stableId: String
        private var srcPHAsset: PHAsset?

        init(coreDataAsset: AssetRecord?) {
            self.fileName = coreDataAsset?.localFileUrl
            self.filePath = nil
            self.originalAsset = coreDataAsset
            self.stableId = UUID().uuidString
            self.caption = coreDataAsset?.caption ?? ""

            if let asset = coreDataAsset, asset.localFileUrl != nil {
                self.isEmpty = false
                if let data = asset.loadAssetData() {
                    self.imageData = UIImage(data: data)
                }
            }
        }

        /// Given a PHAsset, loads the file path, then calls a function to load the actual image for display
        public func setImage(withAsset asset: PHAsset) {
            guard case .image = asset.mediaType else {
                return
            }

            // Mark the old object to be cleared
            self.removeImage()
            self.isEmpty = false

            PhotoUtils.getImageURL(asset: asset) { filePathFound in
                self.filePath = filePathFound
            }

            self.srcPHAsset = asset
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
        public func createAssetRecord(vc: NSManagedObjectContext) -> AssetRecord? {
            // Check if the old object should be deleted:
            if self.shouldDeleteOldAsset {
                self.deleteOldAsset(vc: vc)
            }

            // Check if the fileName didn't change and there is no filePath defined
            // (we check for filePath being defined, bc if it's defined, then it means the user wants to change the image)
            if let orgAsset = self.originalAsset,
               let fileName = orgAsset.localFileUrl,
               fileName == self.fileName,
               self.filePath == nil,
               !self.shouldDeleteOldAsset
            {
                orgAsset.caption = self.caption
                return orgAsset
            }

            // Otherwise, we should create a new asset object
            if let filePath = self.filePath {
                let newAsset = AssetRecord.createNewAsset(withURL: filePath, localIdentifier: self.srcPHAsset?.localIdentifier, vc: vc)
                newAsset?.caption = self.caption
                return newAsset
            }

            return nil
        }

        public func removeImage() {
            self.imageData = nil
            self.isEmpty = true

            // Make sure there actually is something to mark as deleted
            guard let originalAsset = self.originalAsset, let _ = originalAsset.localFileUrl
            else {
                // Otherwise just clearing out the fields does the job (ex workflow: user adds new image, but removes it before saving it
                self.fileName = nil
                self.filePath = nil
                return
            }

            self.shouldDeleteOldAsset = true
        }

        fileprivate func deleteOldAsset(vc: NSManagedObjectContext) {
            guard self.shouldDeleteOldAsset else { return }
            guard let originalAsset = self.originalAsset else { return }

            originalAsset.softDelete()
        }

//        private func load(withUrl url: String) -> UIImage? {
//            let fileURL = FileManager.default.urls(for: .applicationDirectory, in: .userDomainMask).first!.appendingPathComponent(url)
//            do {
//                let imageData = try Data(contentsOf: fileURL)
//                return UIImage(data: imageData)
//            } catch {
//                print("Error loading image : \(error)")
//            }
//            return nil
//        }

        public enum RequestStatus {
            case initialized
            case loading
            case finishedLoading
        }
    }

    // MARK: IngredientReflection

    public struct IngredientReflection {
        public var amount: String
        public var category: CategoryRecord?
        public let stableId: String

        init(coreDataIngredient: Ingredient? = nil) {
            self.amount = coreDataIngredient?.amount ?? ""
            self.category = coreDataIngredient?.category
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

    /// Adds a new asset to the list of assets lol
    /// - Parameter newAssets: An array of PHAssets, which is created by `.photoPicker()`
    public func addAssets(using newAssets: [PHAsset]) {
        let newAssetsCreated = newAssets.compactMap { phAsset in
            let newAssetReflection = AssetRecordReflection(coreDataAsset: nil)
            newAssetReflection.setImage(withAsset: phAsset)
            return newAssetReflection
        }

        self.assets.append(contentsOf: newAssetsCreated)
    }

    /// Mark an asset for removal (doesn't actually delete the asset unless the user saves)
    public func removeAsset(at index: Int) {
        guard index < self.assets.count else { return }
        self.assets[index].removeImage()
    }

    // MARK: Helper functions to convert Reflection <-> CoreData model

    func insertReflectionInto(object record: RecipeRecord) -> RecipeRecord {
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
        record.thumbnail = self.thumbnail.createAssetRecord(vc: vc)
        record.ingredients = NSOrderedSet(array: self.getCoreDataIngredients(vc: vc))
        record.sections = NSOrderedSet(array: self.getCoreDataSections(vc: vc))
        let temp = NSOrderedSet(array: self.getCoreDataAssets(vc: vc))
        record.assets = temp
        print("Done")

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
            constructedIngredient.category = reflectedIngredient.category
            return constructedIngredient
        }
    }

    private func getCoreDataAssets(vc: NSManagedObjectContext) -> [AssetRecord] {
        return self.assets.compactMap { reflectedAsset in
            reflectedAsset.createAssetRecord(vc: vc)
        }
    }
}
