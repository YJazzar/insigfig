//
//  RecipeEditor.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 2/12/23.
//

import SwiftUI

func convertState<T>(val: T?, defaultVal: T) -> State<T> {
    return State<T>(initialValue: val ?? defaultVal)
}

struct RecipeEditor: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation

    private let logger = LoggerFactory("RecipeEditor")

    @State private var originalRecipe: Recipe?
    @State private var name: String
    @State private var category: String
    @State private var sections: [RecipeSection]
    @State private var ingredients: [Ingredient]
    @State private var thumbnail: UIImage?

    init(recipe: Recipe? = nil) {
        // Copy over all the properties
        self._originalRecipe = State(initialValue: recipe)
        self._name = convertState(val: recipe?.name, defaultVal: "")
        self._category = convertState(val: recipe?.category, defaultVal: "")
        self._sections = convertState(val: recipe?.sections?.array as? [RecipeSection], defaultVal: [])
        self._ingredients = convertState(val: recipe?.ingredients?.allObjects as? [Ingredient], defaultVal: [])

        // ... and the image if it exists
        if let img = recipe?.thumbnail {
            self._thumbnail = .init(initialValue: UIImage(data: img))
        }
    }

    var body: some View {
        VStack {
            Form {
                self.RecipeHeaderInfo()

                List {
                    self.IngredientsSection()

                    ForEach(self.sections, id: \.self) { section in
                        self.StepsSection(section: section)
                    }
                }

                Button("Save", action: {
                    self.saveRecipe()
                })
            }
        }
    }

    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        Group {
            TextField("Recipe name", text: self.$name)
            TextField("Category", text: self.$category)
        }
    }

    @ViewBuilder
    func IngredientsSection() -> some View {
        Section {
            ForEach(ingredients, id: \.self) { ingredient in
                Text("\(ingredient.amount ?? ""): \(ingredient.name ?? "")")
            }
        } header: {
            Text("Ingredients")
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

    func saveRecipe() {
        if let existingRecipe = self.originalRecipe {
            self.insertNewRecipeData(usingRecipeObj: existingRecipe)
        } else {
            let newRecipe = Recipe(context: self.viewContext)
            self.insertNewRecipeData(usingRecipeObj: newRecipe)
        }
    }

    func insertNewRecipeData(usingRecipeObj recipe: Recipe) {
        recipe.name = self.name
        recipe.category = self.category
        recipe.thumbnail = self.thumbnail?.pngData()
        recipe.ingredients = NSSet(array: self.ingredients)
        recipe.sections = NSOrderedSet(array: self.sections)

        do {
            if self.viewContext.hasChanges {
                try self.viewContext.save()
                self.presentation.wrappedValue.dismiss()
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
        return RecipeEditor(recipe: TnyByteMocks.generateRandomRecipe(context: vc))
    }
}
