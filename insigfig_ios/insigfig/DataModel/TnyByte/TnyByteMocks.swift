//
//  Recipe.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import Foundation

class TnyByteMocks {
    static func generateRandomRecipe(context vc: NSManagedObjectContext, name: String? = nil, category: String? = nil) -> Recipe {
        let recipe = Recipe(context: vc)
        recipe.name = name ?? "Recipe name"
        recipe.category = category ?? "category name"
        recipe.editTimeStamp = Date.now
        recipe.dateEntered = Date.now

        // Create some sections and steps
        var sections: [RecipeSection] = []
        for i in 1 ... 4 {
            var steps: [RecipeStep] = []
            for j in 1 ... 5 {
                let step = RecipeStep(context: vc)
                step.instruction = "Recipe step instruction \(j) for recipe"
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
            ingredient.name = "ingredient name \(j) for recipe"
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }
        recipe.ingredients = NSSet(array: ingredients)
        return recipe
    }
}
