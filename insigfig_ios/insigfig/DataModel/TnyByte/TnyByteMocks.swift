//
//  Recipe.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import Foundation

class TnyByteMocks {
    static func generateRandomRecipe(context vc: NSManagedObjectContext, title: String? = nil, categoryName: String? = nil) -> RecipeRecord {
        let recipe = RecipeRecord(context: vc)
        recipe.title = title ?? "Recipe name"
//        recipe.category = {
//            let t = CategoryRecord(context: vc)
//            t.name = categoryName ?? "category name"
//            t.descriptor = CategoryDescriptors.TB_RecipeCategory.rawValue
//            return t
//        }()
        recipe.editTimeStamp = Date.now
        recipe.dateEntered = Date.now

        // Create some sections and steps
        var sections: [RecipeSection] = []
        for i in 1 ... 4 {
            var steps: [RecipeStep] = []
            for j in 1 ... 5 {
                let step = RecipeStep(context: vc)
                step.instruction = "Recipe step instruction \(j) for recipe \njkjhkj\nsdsf\nsfsdf\n[End]"
                steps.append(step)
            }
            let sec = RecipeSection(context: vc)
            sec.title = "Section \(i)"
            sec.steps = NSOrderedSet(array: steps)
            sections.append(sec)
        }
        recipe.sections = NSOrderedSet(array: sections)

        var ingredients: [Ingredient] = []
        for j in 1 ... 5 {
            let ingredient = Ingredient(context: vc)
            ingredient.category = {
                let t = CategoryRecord(context: vc)
                t.name = "ingredient name \(j) for recipe"
                t.descriptor = CategoryDescriptors.TB_RecipeIngredient.rawValue
                return t
            }()
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }
        recipe.ingredients = NSOrderedSet(array: ingredients)
        return recipe
    }
}
