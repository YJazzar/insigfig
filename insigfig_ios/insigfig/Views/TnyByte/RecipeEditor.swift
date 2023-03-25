//
//  RecipeEditor.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 2/12/23.
//

import PopupView
import SwiftUI

func convertState<T>(val: T?, defaultVal: T) -> State<T> {
    return State<T>(initialValue: val ?? defaultVal)
}

struct RecipeEditor: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation
    
    private let logger = LoggerFactory("RecipeEditor")
    
    /// Contains the view context the recipe should be saved to. Entity will be reused on every save
    /// (to avoid creating duplicate recipes in the db)
    @State private var targetRecipe: Recipe?
    
    /// Recipe input  fields
    @StateObject private var recipeReflection: RecipeReflection
    
    @State private var showSaveAlert: Bool
    @State private var showUnknownSaveError: Bool = false
    @State private var showFixValidationErrors: Bool = false
    @State private var validationErrors: [RecipeValidationError] = []
    
    @FocusState private var categoryIsFocused
    
    init(recipe: Recipe?) {
        self._showSaveAlert = .init(initialValue: false)
        self._targetRecipe = .init(initialValue: recipe)
        
        // Create the reflection object
        self._recipeReflection = StateObject(wrappedValue: RecipeReflection.createReflection(srcRecipe: recipe))
    }
    
    var body: some View {
        // Don't ask me why GeometryReader() is needed here (╯°□°)╯︵ ┻━┻
        // JKJKJK. The GeometryReader is needed for popupView to work correctly
        // (needs it to read the frame and know where to place its own view)
        GeometryReader { _ in
            Form {
                self.RecipeHeaderInfo()
                
                List {
                    self.IngredientsSection()
                    
                    ForEach(Array(zip(self.$recipeReflection.sections.indices, self.recipeReflection.sections)), id: \.0) { index, section in
                        RecipeSectionEditView(sectionIndex: index, section: section, recipeErrors: self.$validationErrors)
                    }.id("SectionContainer")
                }
                
                Button("Save \(String(describing: self.targetRecipe?.objectID))", action: {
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
                logger.info("View appeared with the recipe: \(String(describing: self.targetRecipe))")
            }
            .alert("Exit without saving?", isPresented: self.$showSaveAlert) {
                Button("Save", action: {
                    self.saveRecipe()
                }).keyboardShortcut(.defaultAction)
                Button("Cancel", role: .cancel, action: {
                    logger.debug("Click: Cancel was clicked. User is back in the editor")
                })
                Button("Don't Save", role: .destructive, action: {
                    logger.debug("Click: Recipe editor closed without saving.")
                    self.presentation.wrappedValue.dismiss()
                })
            }
        }
        .popup(isPresented: self.$showUnknownSaveError) {
            Text("Failed to save. Check error log")
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(.red)
                .cornerRadius(20.0)
        } customize: {
            $0.type(.floater(verticalPadding: 10))
                .position(.bottom)
                .autohideIn(2)
        }
        .popup(isPresented: self.$showFixValidationErrors) {
            Text("Fix errors to save")
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(.red)
                .cornerRadius(20.0)
        } customize: {
            $0.type(.floater(verticalPadding: 10))
                .position(.bottom)
                .autohideIn(2)
        }
    }

    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        Group {
            // Add a text element for the name, and any errors that we should show
            TextField("Recipe name", text: self.$recipeReflection.title)
            let nameErrors: String = self.validationErrors.compactMap { errType in
                if case .name(let explanation) = errType {
                    return explanation
                }
                return nil
            }.joined(separator: ", ")
            if nameErrors != "" {
                Text(nameErrors)
                    .foregroundColor(.red)
            }
            
            Section {
                // Add the category selector
                CategorySelector(
                    categoryDesc: .TB_RecipeCategory,
                    categoryInput: self.$recipeReflection.category,
                    ghostText: "Category"
                ).focused(self.$categoryIsFocused)
                
            } header: {
                Text("Category")
            } footer: {
                // Add any errors found
                Group {
                    let categoryErrors: String = self.validationErrors.compactMap { errType in
                        if case .category(let explanation) = errType {
                            return explanation
                        }
                        return nil
                    }.joined(separator: ", ")
                    if categoryErrors != "" {
                        Text(categoryErrors)
                            .foregroundColor(.red)
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    func IngredientsSection() -> some View {
        let ingredientErrors = RecipeFunctions.getIngredientErrorMap(errors: self.validationErrors)
        Section {
            let zippedIngredients = zip(self.$recipeReflection.ingredients.indices, self.$recipeReflection.ingredients)
            ForEach(Array(zippedIngredients), id: \.1.wrappedValue.stableId) { index, ingredient in
                VStack(alignment: .leading) {
                    HStack {
                        TextField("Amnt", text: ingredient.amount)
                            .fixedSize(horizontal: true, vertical: false)
                        Divider()
                        TextField("ingredient", text: ingredient.name)
                            .border(.blue)
                    }
                    if let errorText = ingredientErrors[index] {
                        Text(errorText)
                            .foregroundColor(.red)
                    }
                }
            }
            .onDelete(perform: self.deleteIngredient)
            .onMove(perform: self.moveIngredients)
            .id("ingredientSection")
            
            Button(action: self.addIngredient) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.green)
                    Text("Add")
                }
            }
        } header: {
            Text("Ingredients")
        } footer: {
            Group {
                if let errorText = ingredientErrors[nil] {
                    Text(errorText)
                        .foregroundColor(.red)
                }
            }
        }
    }
    
    func addIngredient() {
        self.recipeReflection.ingredients.append(RecipeReflection.IngredientReflection())
        self.revalidate()
    }
    
    func moveIngredients(fromOffsets: IndexSet, toOffset: Int) {
        self.recipeReflection.ingredients.move(fromOffsets: fromOffsets, toOffset: toOffset)
        self.revalidate()
    }
    
    func deleteIngredient(offsets: IndexSet) {
        withAnimation {
            var newIngredients: [RecipeReflection.IngredientReflection] = []
            for (index, ingredient) in self.recipeReflection.ingredients.enumerated() {
                if !offsets.contains(index) {
                    newIngredients.append(ingredient)
                }
            }
            self.recipeReflection.ingredients = newIngredients
            self.revalidate()
        }
    }
    
    /// This function is used to update the view's validation errors whenever it is deemed necessary
    func revalidate() {
        self.validationErrors = RecipeFunctions.mergeAndValidate(
            vc: self.viewContext,
            record: self.targetRecipe ?? Recipe(context: self.viewContext),
            reflection: self.recipeReflection
        )
    }
    
    func saveRecipe() {
        self.logger.info("Click: Recipe editor saved")
        self.categoryIsFocused = false // otherwise a crash happens.... (╯°□°)╯︵ ┻━┻
        
        // Default in a new recipe object if necessary, then save off the new entity reference to the view
        let targetRecipe = self.targetRecipe ?? Recipe(context: self.viewContext)
        self.targetRecipe = targetRecipe
        
        // Try to save
        let result: SaveStatus = RecipeFunctions.mergeAndInsertInto(
            vc: self.viewContext,
            record: targetRecipe,
            reflection: self.recipeReflection
        )
        
        // Handle the result
        switch result {
        case .success:
            // Dismiss the view if it was a-okay
            self.presentation.wrappedValue.dismiss()
            self.validationErrors = []
            
        case .validationFailed(let errors):
            // Show validation errors
            self.logger.debug(String(describing: errors))
            // Inform user that an error occurred
            self.validationErrors = errors
            self.showFixValidationErrors = true
            
        case .saveFailed:
            // Inform user that an error occurred
            self.showUnknownSaveError = true
            self.logger.error("Unknown error occurred while saving recipe.")
            self.logger.error("Recipe's SaveStatus: \(String(describing: result))")
        }
    }
}

struct RecipeSectionEditView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    public var sectionIndex: Int
    @ObservedObject public var section: RecipeReflection.SectionReflection
    @Binding public var recipeErrors: [RecipeValidationError]
   
    var body: some View {
        let errorString = RecipeFunctions.getSectionError(errors: self.recipeErrors, forSection: self.sectionIndex)
        Section {
            List {
                let zippedSteps = zip(self.section.steps, self.$section.steps)
                ForEach(Array(zippedSteps), id: \.0.stableId) { _, step in
                    ExpandableTextEditor(content: step.instruction, placeholder: "Next step...")
                }
                .onDelete(perform: self.deleteLine)
                .onMove(perform: self.moveLines)
                .id(self.section.steps.count)

                self.AddStepButton()
            }
        } header: {
            TextField("Title", text: self.$section.title)
        } footer: {
            Text(errorString)
                .foregroundColor(.red)
        }
    }
    
    @ViewBuilder
    private func AddStepButton() -> some View {
        Button {
            withAnimation {
                self.section.steps.append(RecipeReflection.StepReflection(instruction: ""))
            }
        } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .foregroundColor(.green)
                Text("Add")
            }
        }
    }
    
    private func deleteLine(offsets: IndexSet) {
        withAnimation {
            var newSteps: [RecipeReflection.StepReflection] = []
            let oldSteps = self.section.steps
            for (index, step) in oldSteps.enumerated() {
                if !offsets.contains(index) {
                    newSteps.append(step)
                }
            }
            self.section.steps = newSteps
        }
    }
    
    private func moveLines(fromOffsets: IndexSet, toOffset: Int) {
        withAnimation {
            self.section.steps.move(fromOffsets: fromOffsets, toOffset: toOffset)
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        return RecipeEditor(recipe: TnyByteMocks.generateRandomRecipe(context: vc))
    }
}
