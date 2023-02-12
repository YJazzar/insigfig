//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    private var log = LoggerFactory("TnyByteView")

    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: "category", ascending: false)])
    var recipes: FetchedResults<Recipe>

    var body: some View {
        NavigationView {
            VStack {
                List {
                    ForEach(self.recipes, id: \.self) { recipe in
                        NavigationLink {
                            RecipeView(recipe: recipe)
                        } label: {
                            Text(recipe.name ?? "-")
                        }
                    }.onDelete(perform: self.deleteRecipe)
                }
            }.toolbar {
                ToolbarItem {
                    NavigationLink {
                        RecipeEditor()
                    } label: {
                        Image(systemName: "plus")
                        Text("New")
                    }

                    Button("Random gen") {
                        randomGenerate(vc: self.viewContext)
                    }
                }
            }
        }
    }

    func deleteRecipe(offsets: IndexSet) {
        withAnimation {
            offsets.map { recipes[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
                log.debug("Recipe deleted")
            } catch {
                log.error("Error while trying to delete a recipe. Check error view for callstack")
                let nsError = error as NSError
                _ = InSigError(title: "Could not delete recipe", msg: "Action was triggered by user", inner_err: String(describing: nsError))
            }
        }
    }
}

func randomGenerate(vc: NSManagedObjectContext) {
    for i in 1...5 {
        let recipe = Recipe(context: vc)
        recipe.name = "Recipe \(i) \(DateUtils.compactPrintDate(Date.now))"
        recipe.category = "category \(i)"
        recipe.editTimeStamp = Date.now
        recipe.dateEntered = Date.now

        var steps: [RecipeStep] = []
        for j in 1...5 {
            let step = RecipeStep(context: vc)
            step.instruction = "Recipe step instruction \(j) for recipe \(i)"
            step.order = Int32(j)
            steps.append(step)
        }
        recipe.steps = NSSet(array: steps)

        var ingredients: [Ingredient] = []
        for j in 1...5 {
            let ingredient = Ingredient(context: vc)
            ingredient.name = "ingredient name \(j) for recipe \(i)"
            ingredient.amount = "a lot"
            ingredients.append(ingredient)
        }
        recipe.ingredients = NSSet(array: ingredients)
    }
    do {
        try vc.save()
    } catch {}
}

struct TnyByteView_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        randomGenerate(vc: vc)

        return
            TnyByteView()
                .environmentObject(KratosClient()).environmentObject(UserSettings())
                .environmentObject(UserInfo())
                .environment(\.managedObjectContext, vc)
    }
}
