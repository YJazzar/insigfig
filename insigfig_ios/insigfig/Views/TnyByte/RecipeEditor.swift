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
                    
                    ForEach(Array(zip(self.$recipeReflection.sections.indices, self.$recipeReflection.sections)), id: \.0) { index, _ in
                        RecipeSectionEditView(sectionIndex: index, reflection: self.recipeReflection, recipeErrors: self.$validationErrors)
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
                    self.viewContext.reset()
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
                )
                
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
            ForEach(Array(zippedIngredients), id: \.0) { index, ingredient in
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
            .onDelete(perform: self.deleteIngredient)
            .id("ingredientSection")
            
            Button {
                self.recipeReflection.ingredients.append(RecipeReflection.IngredientReflection())
            } label: {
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
    
    func deleteIngredient(offsets: IndexSet) {
        withAnimation {
            var newIngredients: [RecipeReflection.IngredientReflection] = []
            for (index, ingredient) in self.recipeReflection.ingredients.enumerated() {
                if !offsets.contains(index) {
                    newIngredients.append(ingredient)
                }
            }
            self.recipeReflection.ingredients = newIngredients
        }
    }
    
    func saveRecipe() {
        self.logger.info("Click: Recipe editor saved")
    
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
    @ObservedObject public var reflection: RecipeReflection
    @Binding public var recipeErrors: [RecipeValidationError]
    
//    init(sectionIndex: Int, section: ObservedObject<RecipeReflection.SectionReflection>, recipeErrors: Binding<[RecipeValidationError]>) {
//        self.sectionIndex = sectionIndex
//        self._section = section
//        self._recipeErrors = recipeErrors
    ////        self._steps = State(initialValue: section.steps.wrappedValue?.array as? [RecipeStep] ?? [])
//    }
    
    var body: some View {
        let errorString = RecipeFunctions.getSectionError(errors: self.recipeErrors, forSection: self.sectionIndex)
        Section {
            List {
//                if let steps = self.$steps {
                let zippedSteps = zip(self.$reflection.sections[sectionIndex].steps.indices, self.$reflection.sections[sectionIndex].steps)
                ForEach(Array(zippedSteps), id: \.0) { _, step in
                       
                    ExpandableTextEditor(content: step.instruction)
                        .edgesIgnoringSafeArea(.bottom)
                    TextField(text: step.instruction, label: {
                        Text("label")
                    })
//                        TextEditor(text: .init(step.instruction, ""))
//                            .lineSpacing(0)
//                            .fixedSize(horizontal: false, vertical: true)
//                            .scrollDisabled(true)
                           
//                        Text(step.instruction ?? "")
                }
                .onDelete(perform: self.deleteLine)
                .id("\(self.sectionIndex)-\(self.reflection.sections[sectionIndex].steps.count)")
//                }
                
                self.AddStepButton()
            }
        } header: {
            TextField("Title", text: self.$reflection.sections[sectionIndex].title)
        } footer: {
            Text(errorString)
                .foregroundColor(.red)
        }
    }
    
    @ViewBuilder
    private func AddStepButton() -> some View {
        Button {
            self.reflection.sections[sectionIndex].steps.append(RecipeReflection.StepReflection(instruction: ""))
            self.reflection.sections[sectionIndex].objectWillChange.send()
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
            let oldSteps = self.reflection.sections[sectionIndex].steps
            for (index, step) in oldSteps.enumerated() {
                if !offsets.contains(index) {
                    newSteps.append(step)
                }
            }
            self.reflection.sections[sectionIndex].steps = newSteps
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        return RecipeEditor(recipe: TnyByteMocks.generateRandomRecipe(context: vc))
    }
}
