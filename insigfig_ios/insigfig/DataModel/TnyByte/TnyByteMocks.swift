//
//  Recipe.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import Foundation

class TnyByteMocks {
    private static func getCategory(_ vc: NSManagedObjectContext) -> CategoryRecord {
        let records = CoreDataUtils.wrappedFetchRequest(fetchRequest: CategoryRecord.fetchRequest(), vc: vc)
        if let first = records.first(where: { $0.descriptor == CategoryDescriptors.TB_RecipeCategory.rawValue }) {
            return first
        }

        let testRecord = CategoryRecord(context: vc)
        testRecord.name = "category \(Int.random(in: 1 ... 100))"
        testRecord.descriptor = CategoryDescriptors.TB_RecipeCategory.rawValue
        return testRecord
    }

    static func generateRandomRecipe(context vc: NSManagedObjectContext, title: String? = nil, category: CategoryRecord? = nil) -> RecipeRecord {
        let recipe = RecipeRecord(context: vc)
        recipe.title = title ?? "Recipe name"
        recipe.category = category ?? Self.getCategory(vc)

        // Create some sections and steps
        var sections: [RecipeSection] = []
        for i in 1 ... 4 {
            var steps: [RecipeStep] = []
            for j in 1 ... 5 {
                let step = RecipeStep(context: vc)
                step.instruction = "Recipe step instruction \(j) for recipe \njkjhkj\nsdsf\nsfsdf\n[End]"
                steps.append(step)
            }
            let section = RecipeSection(context: vc)
            section.title = "Section \(i)"
            section.steps = NSOrderedSet(array: steps)
            sections.append(section)
        }
        recipe.sections = NSOrderedSet(array: sections)

        var ingredients: [Ingredient] = []
        for j in 1 ... 5 {
            let ingredient = Ingredient(context: vc)
            ingredient.category = {
                let tempCat = CategoryRecord(context: vc)
                tempCat.name = "ingredient name \(j) for recipe"
                tempCat.descriptor = CategoryDescriptors.TB_RecipeIngredient.rawValue
                return tempCat
            }()
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }
        recipe.ingredients = NSOrderedSet(array: ingredients)
        return recipe
    }
}
