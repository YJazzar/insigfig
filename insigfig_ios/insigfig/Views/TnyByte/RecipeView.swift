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
    private let logger = LoggerFactory("RecipeView")

    init(recipe: Recipe) {
        self._recipe = State(initialValue: recipe)
        logger.debug("New recipe id: \(recipe.objectID)")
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
                    if let sections = self.recipe.sections?.array as? [RecipeSection] {
                        ForEach(sections, id: \.objectID) { section in
                            self.StepsSection(section: section)
                        }
                    }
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
        return Group {
            Text(recipe.title ?? "-")
            Text(recipe.category?.name ?? "-")
        }
    }

    @ViewBuilder
    func IngredientsSection() -> some View {
        if let ingredients = recipe.ingredients?.allObjects as? [Ingredient] {
            Section {
                ForEach(ingredients, id: \.objectID) { ingredient in
                    Text("\(ingredient.amount ?? ""): \(ingredient.name ?? "")")
                }
            } header: {
                Text("Ingredients")
            }
        }
    }

    @ViewBuilder
    func StepsSection(section: RecipeSection) -> some View {
        let steps = section.steps?.array as? [RecipeStep] ?? []

        Section {
            ForEach(Array(steps.enumerated()), id: \.element) { index, step in
                Text("\(index): \(step.instruction ?? "")")
            }
        } header: {
            if let title = section.title {
                Text(title)
            }
        }
    }
}

struct RecipeView_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return RecipeView(recipe: recipe)
//        return RecipeView(recipe: recipe, inEditMode: true)
    }
}
