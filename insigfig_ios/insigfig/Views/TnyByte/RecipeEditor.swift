//
//  RecipeEditor.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 2/12/23.
//

import SwiftUI

struct RecipeEditor: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation

    private let logger = LoggerFactory("RecipeEditor")

    @Binding var recipeBinding: Binding<Recipe?>
    var recipe: Binding<Recipe?> {
        Binding(
            get: {
                Recipe()
            },
            set: { newValue in
                onRecipeChanged(recipe: newValue)
            }
        )
    }

    @State private var name: String = ""
    @State private var category: String = ""
    @State private var steps: [RecipeStep] = []
    @State private var ingredients: [Ingredient] = []
    @State private var thumbnail: UIImage? = nil

//    init(recipe: Recipe? = nil) {
//        self.onRecipeChanged(recipe: recipe)
//    }

    func onRecipeChanged(recipe: Recipe?) {
        if let recipe {
            // Copy over all the properties
            self.name = recipe.name ?? ""
            self.category = recipe.category ?? ""
            self.steps = recipe.steps?.allObjects as? [RecipeStep] ?? []
            self.ingredients = recipe.ingredients?.allObjects as? [Ingredient] ?? []

            // ... and the image if it exists
            if let img = recipe.thumbnail {
                self.thumbnail = UIImage(data: img)
            }
        }
    }

    var body: some View {
        VStack {
            Form {
                self.RecipeHeaderInfo()

                List {
                    self.IngredientsSection()
                    self.StepsSection()
                }

                Button("Save", action: {
                    self.saveRecipe()
                })
            }
        }
    }

    func RecipeHeaderInfo() -> some View {
        Group {
            TextField("Recipe name", text: self.$name)
            TextField("Category", text: self.$category)
        }
    }

    func IngredientsSection() -> some View {
        return Section {
            ForEach(ingredients, id: \.self) { ingredient in
                Text("\(ingredient.amount ?? ""): \(ingredient.name ?? "")")
            }
        } header: {
            Text("Ingredients")
        }
    }

    func StepsSection() -> some View {
        return Section {
            ForEach(steps, id: \.self) { step in
                Text("\(step.order): \(step.instruction ?? "")")
            }
        } header: {
            Text("Steps")
        }
    }

    func saveRecipe() {
        let recipe = Recipe(context: self.viewContext)
        recipe.name = self.name
        recipe.category = self.category
        recipe.thumbnail = self.thumbnail?.pngData()
        recipe.ingredients = NSSet(array: self.ingredients)
        recipe.steps = NSSet(array: self.steps)

        self.presentation.wrappedValue.dismiss()

        do {
            if self.viewContext.hasChanges {
                try self.viewContext.save()
            } else {
                self.logger.info("Recipe didn't change, nothing to be saved.")
            }
        } catch {
            self.logger.error("Could not save the recipe being edited.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: error)
            )
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext

        let recipe = Recipe(context: vc)
        recipe.name = "Recipe name"
        recipe.category = "category name"
        recipe.editTimeStamp = Date.now
        recipe.dateEntered = Date.now
        var steps: [RecipeStep] = []
        for j in 1 ... 5 {
            let step = RecipeStep(context: vc)
            step.instruction = "Recipe step instruction \(j) for recipe"
            steps.append(step)
        }
        recipe.steps = NSSet(array: steps)

        var ingredients: [Ingredient] = []
        for j in 1 ... 5 {
            let ingredient = Ingredient(context: vc)
            ingredient.name = "ingredient name \(j) for recipe"
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }
        recipe.ingredients = NSSet(array: ingredients)

        return RecipeEditor(recipe: Recipe(context: vc))
        //        return RecipeView(recipe: recipe, inEditMode: true)
    }
}
