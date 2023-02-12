//
//  RecipeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

struct RecipeView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State var recipe: Recipe
    @FetchRequest var ingredients: FetchedResults<Ingredient>
    @FetchRequest var steps: FetchedResults<RecipeStep>

    private let logger = LoggerFactory("RecipeView")

    init(recipe: Recipe) {
        self._recipe = State(initialValue: recipe)
        self._ingredients = FetchRequest(
            entity: Ingredient.entity(),
            sortDescriptors: [NSSortDescriptor(key: "name", ascending: true)],
            predicate: NSPredicate(format: "recipe == %@", recipe)
        )
        self._steps = FetchRequest(
            entity: RecipeStep.entity(),
            sortDescriptors: [NSSortDescriptor(key: "order", ascending: true)],
            predicate: NSPredicate(format: "recipe == %@", recipe)
        )
    }

    var body: some View {
        VStack {
            Form {
                self.RecipeHeaderInfo()
                if let img = recipe.thumbnail {
                    if let real_img = UIImage(data: img) {
                        Image(uiImage: real_img)
                    }
                }

                List {
                    self.IngredientsSection()
                    self.StepsSection()
                }
            }
        }.toolbar {
            ToolbarItem {
                NavigationLink {
                    RecipeEditor(recipe: self.recipe)
                } label: {
                    Text("Edit")
                }
            }
        }
    }

    func RecipeHeaderInfo() -> some View {
        Group {
            Text(recipe.name ?? "-")
            Text(recipe.category ?? "-")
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

        var steps: [RecipeStep] = []
        for j in 1 ... 5 {
            let step = RecipeStep(context: vc)
            step.instruction = "Recipe step instruction \(j) for recipe"
            steps.append(step)
        }

        var ingredients: [Ingredient] = []
        for j in 1 ... 5 {
            let ingredient = Ingredient(context: vc)
            ingredient.name = "ingredient name \(j) for recipe"
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }

        let recipe = Recipe(context: vc)
        recipe.ingredients = NSSet(array: ingredients)
        recipe.steps = NSSet(array: steps)
        recipe.name = "Recipe name"
        recipe.category = "category name2"
        recipe.editTimeStamp = Date.now
        recipe.dateEntered = Date.now
        do {
            try vc.save()
        } catch {}

        return RecipeView(recipe: recipe)
//        return RecipeView(recipe: recipe, inEditMode: true)
    }
}
