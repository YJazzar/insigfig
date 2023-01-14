//
//  RecipeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import SwiftUI

class RecipeWrapper: ObservableObject {
    @Published var recipe: Recipe
    init(recipe: Recipe) { self.recipe = recipe }
}

struct RecipeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    private let logger = LoggerFactory("RecipeView")

    public let recipe: Recipe

    @FetchRequest var ingredients: FetchedResults<Ingredient>
    @FetchRequest var steps: FetchedResults<RecipeStep>

    init(recipe: Recipe) {
        self.recipe = recipe
        self._ingredients = FetchRequest(
            entity: Ingredient.entity(),
            sortDescriptors: [NSSortDescriptor(key: "name", ascending: true)],
            predicate: NSPredicate(format: "recipe == %@", self.recipe)
        )
        self._steps = FetchRequest(
            entity: RecipeStep.entity(),
            sortDescriptors: [NSSortDescriptor(key: "order", ascending: true)],
            predicate: NSPredicate(format: "recipe == %@", self.recipe)
        )
    }

    var body: some View {
        VStack {
            Text(recipe.name ?? "-")
            Text(recipe.category ?? "-")
            List {
                self.IngredientsSection()
                self.StepsSection()
            }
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
}

struct RecipeView_Previews: PreviewProvider {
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

        return RecipeView(recipe: recipe)
    }
}
