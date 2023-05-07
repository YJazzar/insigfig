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
public class TnyByteViewData: ObservableObject {
    /// An array of sections to display in TnyByteView
    @Published public var sortedCategoryGroups: [RecipeCategorySection]
    /// Should be used to display a progress view when the data might be stale
    @Published public var isResorting: Bool
    /// Controls the number of recipes to show in each block if recipes don't have a thumbnail
    /// Helps make it easy to squash multiple recipes into a smaller space
    @Published public var rowsInNoImage: Int
    /// Controls whether soft deleted recipes should be hidden
    @Published public var showHidden: Bool

    init(sortedCategoryGroups: [RecipeCategorySection], rowsInNoImage: Int = 4) {
        self.sortedCategoryGroups = sortedCategoryGroups
        self.isResorting = true
        self.rowsInNoImage = rowsInNoImage
        self.showHidden = false
    }

    /// When the list of recipes changes, this function can be used to re-compute the view data
    func resortRecipes(recipes: FetchedResults<RecipeRecord>) {
        withAnimation {
            self.isResorting = true
//            self.sortedCategoryGroups = []
        }
        print("Show hidden: \(self.showHidden)")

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

    private func resortRecipesBackgroundTask(recipes: FetchedResults<RecipeRecord>) -> [RecipeCategorySection] {
        // Create a map where we sort the recipes within each category group
        // (We don't yet sort across category groups
        var map: [CategoryRecord: RecipeCategorySection] = [:]
        for recipe in recipes {
            guard let category = recipe.category else { continue }

            // Don't do anything with the recipe if it was soft deleted and we aren't showing those
            if recipe.isSoftDeleted() {
                if !self.showHidden {
                    print("skipped one")
                    continue
                }
            }

            if map[category] == nil {
                map[category] = RecipeCategorySection(category: category)
            }
            map[category]?.addRecipe(recipe: recipe, rowsInNoImage: self.rowsInNoImage)
        }

        // Created the list of sorted keys to sort the data in the map
        let sortedCategoryKeys = map.keys.sorted(by: { lhs, rhs in (lhs.name ?? "") > (rhs.name ?? "") })

        // Now sort the category groups and add save the data to the class properties
        var sortedCategoryGroups: [RecipeCategorySection] = []
        for category in sortedCategoryKeys {
            guard let sortedRecipeGroup = map[category] else { continue }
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
        public var recipesWithImages: [RecipeRecord]
        /// Recipes with no thumbnails will share a block in the parent LazyVGrid. Each array at a given index represents all the recipes
        /// that're expected to share the save block
        public var recipesWithNoImages: [[RecipeRecord]]

        init(category: CategoryRecord) {
            self.category = category
            self.recipesWithImages = []
            self.recipesWithNoImages = []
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
