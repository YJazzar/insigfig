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

    /// Contains the view context the recipe should be saved to. Entity will be reused on every save
    /// (to avoid creating duplcate recipes in the db)
    @State private var originalRecipe: Recipe?

    /// Recipe input  fields
    @State private var name: String
    @State private var category: CategoryDef?
    @State private var sections: [RecipeSection]
    @State private var ingredients: [Ingredient]
    @State private var thumbnail: UIImage?
    @State private var showSaveAlert: Bool

    init(recipe: Recipe? = nil) {
        self._showSaveAlert = .init(initialValue: false)

        // Copy over all the properties
        self._originalRecipe = State(initialValue: recipe)
        self._name = convertState(val: recipe?.name, defaultVal: "")
        self._sections = convertState(val: recipe?.sections?.array as? [RecipeSection], defaultVal: [])
        self._ingredients = convertState(val: recipe?.ingredients?.allObjects as? [Ingredient], defaultVal: [])
        self._category = convertState(val: recipe?.category, defaultVal: nil)

        // ... and the image if it exists
        if let img = recipe?.thumbnail {
            self._thumbnail = .init(initialValue: UIImage(data: img))
        }

        self._category = convertState(val: recipe?.category, defaultVal: nil)

        self.ingredients.forEach { ingredient in
            ingredient.amount = ingredient.amount ?? ""
            ingredient.name = ingredient.name ?? ""
        }
    }

    var body: some View {
        Form {
            self.RecipeHeaderInfo()

            List {
                self.IngredientsSection()

                ForEach(self.sections, id: \.self) { section in
                    RecipeSectionEditView(section: section)
                }
            }

            Button("Save", action: {
                self.saveRecipe()
            })
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle("Edit recipe")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    logger.debug("Click: Back button in recipe editor")
                    self.showSaveAlert = true
                } label: {
                    HStack {
                        Image(systemName: "chevron.backward")
                        Text("Back")
                    }
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    logger.debug("Click: Save button in recipe editor")
                    self.saveRecipe()
                } label: {
                    Text("Done")
                }
            }
        }
        .onAppear {
            logger.info("View appeared with the recipe: \(String(describing: self.originalRecipe))")
        }
        .alert("Exit without saving?", isPresented: self.$showSaveAlert) {
            Button("Save", action: {
                self.saveRecipe()
            }).keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel, action: {
                logger.debug("Click: Cancel was clicked. User is back in the editor")
                self.viewContext.reset()
            })
            Button("Don't Save", role: .destructive, action: {
                logger.debug("Click: Recipe editor closed without saving.")
                self.presentation.wrappedValue.dismiss()
            })
        }
    }

    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        Group {
            TextField("Recipe name", text: self.$name)
            Section {
                CategorySelector(
                    categoryDesc: .TB_RecipeCategory,
                    categoryInput: self.$category,
                    ghostText: "Category"
                )
            } header: {
                Text("Category")
            }
        }
    }

    @ViewBuilder
    func IngredientsSection() -> some View {
        Section {
            ForEach($ingredients, id: \.self) { ingredient in
                HStack {
                    TextField("Amnt", text: .init(ingredient.amount, ""))
                        .fixedSize(horizontal: true, vertical: false)
                    Divider()
                    TextField("ingredient", text: .init(ingredient.name, ""))
                        .border(.blue)
                }
            }
            Button {
                let newIngredient = Ingredient(context: self.viewContext)
//                newIngredient.name = ""
//                newIngredient.amount = ""
                self.ingredients.append(newIngredient)

            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.green)
                    Text("Add")
                }
            }
        } header: {
            Text("Ingredients")
        }
    }

    func saveRecipe() {
        self.logger.info("Click: Recipe editor saved")
        if let existingRecipe = self.originalRecipe {
            self.saveNewRecipeData(usingRecipeObj: existingRecipe, isInsert: false)
            return
        }

        let newRecipe = Recipe(context: self.viewContext)
        self.saveNewRecipeData(usingRecipeObj: newRecipe, isInsert: true)
    }

    /// @Param isInsert: Set to true if a new recipe is being created. False if it's an update
    func saveNewRecipeData(usingRecipeObj recipe: Recipe, isInsert: Bool) {
        recipe.name = self.name
        recipe.thumbnail = self.thumbnail?.pngData()
        recipe.ingredients = NSSet(array: self.ingredients)
        recipe.sections = NSOrderedSet(array: self.sections)
        recipe.editTimeStamp = Date.now

        // Make sure the correct context is set
        if self.category?.managedObjectContext != self.viewContext {
            self.logger.error("A CategoryDef record somehow had the wrong (or no) viewContext set.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A CategoryDef record somehow had the wrong (or no) viewContext set. This is not expected when saving in RecipeEditor",
                inner_err: String(describing: self)
            )
        } else {
            recipe.category = self.category
        }

        // Validate the recipe object first
        do {
            try self.validateRecipeData(recipe: recipe, isInsert: isInsert)
            self.logger.debug("Recipe edits passed validation")
        } catch {
            self.logger.error("Recipe edits failed validation. Data: \(recipe)")
            _ = InSigError(
                title: "Validation errors were found while saving edits made in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly. \n\n Recipe data: \(recipe)",
                inner_err: String(describing: error)
            )
            return
        }

        do {
            if self.viewContext.hasChanges {
                try self.viewContext.save()
                self.logger.debug("Recipe data saved: \(recipe)")
                self.presentation.wrappedValue.dismiss()
            } else {
                self.logger.debug("Recipe didn't change, nothing to be saved.")
            }
        } catch {
            self.logger.error("Could not save the recipe being edited.")
            _ = InSigError(
                title: "Failed to save in RecipeEditor",
                msg: "A recipe was being edited, but the changes were not saved properly.",
                inner_err: String(describing: error.localizedDescription)
            )
        }
    }

    func validateRecipeData(recipe: Recipe, isInsert: Bool) throws {
        if isInsert {
            try recipe.validateForInsert()
            try (recipe.ingredients?.allObjects as? [Ingredient] ?? []).forEach { ingredient in
                try ingredient.validateForInsert()
            }
            try (recipe.sections?.array as? [RecipeSection] ?? []).forEach { section in
                try section.validateForInsert()
                try (section.steps?.array as? [RecipeStep] ?? []).forEach { step in
                    try step.validateForInsert()
                }
            }
            try recipe.category?.validateForInsert()
            return
        }

        try recipe.validateForUpdate()
        try (recipe.ingredients?.allObjects as? [Ingredient] ?? []).forEach { ingredient in
            try ingredient.validateForUpdate()
        }
        try (recipe.sections?.array as? [RecipeSection] ?? []).forEach { section in
            try section.validateForUpdate()
            try (section.steps?.array as? [RecipeStep] ?? []).forEach { step in
                try step.validateForUpdate()
            }
        }
        try recipe.category?.validateForUpdate()
    }
}

struct RecipeSectionEditView: View {
    @State private var steps: [RecipeStep]
    @State private var title: String

    init(section: RecipeSection) {
        self._steps = .init(initialValue: section.steps?.array as? [RecipeStep] ?? [])
        self._title = .init(initialValue: section.title ?? "")
    }

    var body: some View {
        Section {
            ForEach(self.$steps, id: \.self) { step in
                ExpandableTextEditor(content: .init(step.instruction, ""))
                    .edgesIgnoringSafeArea(.bottom)
            }
        } header: {
            TextField("Title", text: self.$title)
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        return RecipeEditor(recipe: TnyByteMocks.generateRandomRecipe(context: vc))
    }
}
