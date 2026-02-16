//
//  TnyByteViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/7/23.
//

import CoreData
import Foundation
import SwiftUI

/// This class will be used to convert the Core Data model into a format that's easy to display
public class TnyByteViewData: NSObject, ObservableObject, NSFetchedResultsControllerDelegate {
    /// An array of sections to display in TnyByteView
    @Published public var sortedCategoryGroups: [RecipeCategorySection]
    /// Should be used to display a progress view when the data might be stale
    @Published public var isResorting: Bool
    /// Controls the number of recipes to show in each block if recipes don't have a thumbnail
    /// Helps make it easy to squash multiple recipes into a smaller space
    @Published public var rowsInNoImage: Int
    @Published public var columns: Int
    /// Controls whether soft deleted recipes should be hidden
    @Published public var showHidden: Bool

    private let fetchedResultsController: NSFetchedResultsController<RecipeRecord>

    init(sortedCategoryGroups: [RecipeCategorySection], rowsInNoImage: Int = 4, columns: Int = 2) {
        self.sortedCategoryGroups = sortedCategoryGroups
        self.isResorting = true
        self.rowsInNoImage = rowsInNoImage
        self.columns = 2
        self.showHidden = false

        self.fetchedResultsController = NSFetchedResultsController(
            fetchRequest: RecipeRecord.fetchRequestWithSortedNames(),
            managedObjectContext: InSigfigPersistenceController.getInstance().viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil)

        super.init()

        fetchedResultsController.delegate = self
        try! fetchedResultsController.performFetch()
        let records = fetchedResultsController.fetchedObjects ?? []

        Task { @MainActor in
            self.resortRecipes(recipes: records)
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        let newRecords = controller.fetchedObjects as? [RecipeRecord] ?? []

        Task { @MainActor in
            self.resortRecipes(recipes: newRecords)
        }
    }

    @MainActor public func refresh() {
        self.resortRecipes(recipes: fetchedResultsController.fetchedObjects ?? [])
    }

    /// When the list of recipes changes, this function can be used to re-compute the view data
    @MainActor private func resortRecipes(recipes: [RecipeRecord]) { // FetchedResults<RecipeRecord>) {
        withAnimation {
            self.isResorting = true
        }

        Task {
            let newSortedData = self.resortRecipesBackgroundTask(recipes: recipes)
            await MainActor.run {
                withAnimation {
                    self.sortedCategoryGroups = newSortedData
                    self.isResorting = false
                }
            }
        }
    }

    /// Once we're in a background thread, this function will be used to actually sort the new recipes into the data structure we need
    private func resortRecipesBackgroundTask(recipes: [RecipeRecord]) -> [RecipeCategorySection] {
        // Create a map where we sort the recipes within each category group
        // (We don't yet sort across category groups
        var recipeCategoryMap: [CategoryRecord: RecipeCategorySection] = [:]
        for recipe in recipes {
            guard let category = recipe.category else { continue }
            guard recipe.syncToken?.hardDeletedAt == nil else { continue }

            // Don't do anything with the recipe if it was soft deleted and we aren't showing those
            if recipe.isSoftDeleted(), !self.showHidden {
                continue
            }

            if recipeCategoryMap[category] == nil {
                recipeCategoryMap[category] = RecipeCategorySection(category: category)
            }
            recipeCategoryMap[category]?.addRecipe(recipe: recipe, rowsInNoImage: self.rowsInNoImage)
        }

        // Created the list of sorted keys to sort the data in the map
        let sortedCategoryKeys = recipeCategoryMap.keys.sorted(by: { ($0.name ?? "") > ($1.name ?? "") })

        // Now sort the category groups and add save the data to the class properties
        var sortedCategoryGroups: [RecipeCategorySection] = []
        for category in sortedCategoryKeys {
            guard let sortedRecipeGroup = recipeCategoryMap[category] else { continue }
            sortedRecipeGroup.completeSort(columnsPerRow: self.columns)
            sortedCategoryGroups.append(sortedRecipeGroup)
        }

        return sortedCategoryGroups
    }

    // MARK: RecipeCategorySection

    /// A RecipeCategorySection represents a section inside of TnyByteView
    public class RecipeCategorySection: ObservableObject {
        /// The category that this section belongs to
        public var category: CategoryRecord
        /// Any recipe that has an image is expected to take up a full block so we have a flat array
        private var recipesWithImages: [RecipeRecord]
        /// Recipes with no thumbnails will share a block in the parent LazyVGrid. Each array at a given index represents all the recipes
        /// that're expected to share the save block
        private var recipesWithNoImages: [[RecipeRecord]]

        /// Once the category section is finalized, recipesWithImages and recipesWithNoImages will be combined into this final array
        public var sortedCells: [[CellType?]]

        public enum CellType: Hashable {
            case hasImage(RecipeRecord)
            case noImageCell([RecipeRecord])

            public func hash(into hasher: inout Hasher) {
                if case let .hasImage(recipe) = self {
                    hasher.combine(recipe)
                }
                if case let .noImageCell(recipes) = self {
                    recipes.forEach { hasher.combine($0) }
                }
            }
        }

        init(category: CategoryRecord) {
            self.category = category
            self.recipesWithImages = []
            self.recipesWithNoImages = []
            self.sortedCells = []
        }

        /// Call once we know we will no longer be adding new recipes (calling the addRecipe() function)
        /// so that the combined array (sortedCells) can be constructed
        func completeSort(columnsPerRow: Int) {
            var recipeArray: [CellType] = self.recipesWithImages.map { .hasImage($0) }
            recipeArray.append(contentsOf: self.recipesWithNoImages.map { .noImageCell($0) })

            self.sortedCells = []

            for index in stride(from: 0, to: recipeArray.count, by: columnsPerRow) {
                var row: [CellType?] = []
                for column in index ... (index + columnsPerRow - 1) {
                    if recipeArray.count > column {
                        row.append(recipeArray[column])
                    } else {
                        row.append(nil)
                    }
                }

                self.sortedCells.append(row)
            }
        }

        func addRecipe(recipe: RecipeRecord, rowsInNoImage: Int) {
            // If we have a thumbnail, then things are easy, just add it to the right array
            if recipe.thumbnail != nil {
                self.recipesWithImages.append(recipe)
                return
            }

            // If there is no image, then try to add the recipe into an another array
            // so that the view can group multiple recipes in one VStack

            var lastGroup = self.recipesWithNoImages.popLast() ?? []
            if lastGroup.count >= rowsInNoImage {
                // If the last group is already full, create a new group for the new recipe
                // (and add back the previous group since it was popped)
                self.recipesWithNoImages.append(lastGroup)
                self.recipesWithNoImages.append([recipe])
            } else {
                // If the last group still has space, add the new recipe to it,
                // then add back the group to the array
                lastGroup.append(recipe)
                self.recipesWithNoImages.append(lastGroup)
            }
        }
    }
}
