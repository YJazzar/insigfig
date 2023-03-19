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

class ObservableRecipe: ObservableObject {
    @Published public var title: String
    @Published public var category: CategoryDef?
    @Published public var sections: [RecipeSectionReflection]
    @Published public var ingredients: [Ingredient]
    @Published public var thumbnail: UIImage?
    
    init(_ title: String, _ category: CategoryDef?, _ sections: [RecipeSection], _ ingredients: [Ingredient], _ thumbnail: UIImage?) {
        self.title = title
        self.category = category
        self.sections = sections.map { RecipeSectionReflection(coreDataSection: $0) }
        self.ingredients = ingredients
        self.thumbnail = thumbnail
    }
    
    public struct RecipeSectionReflection {
        public var title: String
        public var steps: [RecipeStepReflection]
        
        init(coreDataSection: RecipeSection) {
            self.title = coreDataSection.title ?? ""
            self.steps = coreDataSection.stepsArr.map { RecipeStepReflection(instruction: $0.instruction ?? "") }
        }
    }
    
    public struct RecipeStepReflection {
        public var instruction: String
    }
}

struct RecipeEditor: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation
    
    private let logger = LoggerFactory("RecipeEditor")
    
    /// Contains the view context the recipe should be saved to. Entity will be reused on every save
    /// (to avoid creating duplicate recipes in the db)
    @ObservedObject private var originalRecipe: Recipe
    
    /// Recipe input  fields
    @StateObject private var observedRecipe: ObservableRecipe
    
    @State private var showSaveAlert: Bool
    @State private var showUnknownSaveError: Bool = false
    @State private var showFixValidationErrors: Bool = false
    @State private var validationErrors: [RecipeValidationError] = []
    
    init(recipe: Recipe) {
        self._showSaveAlert = .init(initialValue: false)
        
        // Copy over all the properties
        self._originalRecipe = .init(initialValue: recipe)
        
        let title = recipe.title ?? ""
        let sections = recipe.sections?.array as? [RecipeSection] ?? []
        let ingredients = recipe.ingredients?.allObjects as? [Ingredient] ?? []
        let category = recipe.category ?? nil
        
        // ... and the image if it exists
        var thumbnail: UIImage?
        if let img = recipe.thumbnail {
            thumbnail = UIImage(data: img)
        }
        self._observedRecipe = StateObject(wrappedValue: .init(title, category, sections, ingredients, thumbnail))
        
//        self._category = convertState(val: recipe.category, defaultVal: nil)
        
//        self.ingredients.forEach { ingredient in
//            ingredient.amount = ingredient.amount ?? ""
//            ingredient.name = ingredient.name ?? ""
//        }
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
                    
                    ForEach(Array(zip(self.$observedRecipe.sections.indices, self.$observedRecipe.sections)), id: \.0) { index, section in
                        RecipeSectionEditView(sectionIndex: index, section: section, recipeErrors: self.$validationErrors)
                    }
                }
                
                Button("Save \(self.originalRecipe.objectID)", action: {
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
            TextField("Recipe name", text: self.$observedRecipe.title)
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
                    categoryInput: self.$observedRecipe.category,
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
            ForEach(self.$observedRecipe.ingredients, id: \.self) { ingredient in
                HStack {
                    TextField("Amnt", text: .init(ingredient.amount, ""))
                        .fixedSize(horizontal: true, vertical: false)
                    Divider()
                    TextField("ingredient", text: .init(ingredient.name, ""))
                        .border(.blue)
                }
                if let errorText = ingredientErrors[ingredient.wrappedValue] {
                    Text(errorText)
                        .foregroundColor(.red)
                }
            }
            .onDelete(perform: self.deleteIngredient)
            
            Button {
                let newIngredient = Ingredient(context: self.viewContext)
                self.observedRecipe.ingredients.append(newIngredient)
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
            var newIngredients: [Ingredient] = []
            for (index, ingredient) in self.observedRecipe.ingredients.enumerated() {
                if !offsets.contains(index) {
                    newIngredients.append(ingredient)
                }
            }
            self.observedRecipe.ingredients = newIngredients
        }
    }
    
    func saveRecipe() {
        self.logger.info("Click: Recipe editor saved")
        
        // If this is a new recipe, then create a new object for it,
        // otherwise re-use the existing recipe object
        let targetRecipeObj = self.originalRecipe ?? Recipe(context: self.viewContext)
        
        self.observedRecipe.sections = RecipeFunctions.normalizeRecipeSections(sections: self.observedRecipe.sections)
        
        // Try to save
        let result: SaveStatus = RecipeFunctions.mergeAndInsertInto(
            vc: self.viewContext,
            record: targetRecipeObj,
            title: self.observedRecipe.title,
            category: self.observedRecipe.category,
            thumbnail: self.observedRecipe.thumbnail,
            ingredients: self.observedRecipe.ingredients,
            sections: self.observedRecipe.sections
        )
        
        print(self.observedRecipe.sections[0].stepsArr)
        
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
    @Binding public var section: RecipeSectionReflection
    @Binding public var recipeErrors: [RecipeValidationError]
    
    init(sectionIndex: Int, section: Binding<RecipeSection>, recipeErrors: Binding<[RecipeValidationError]>) {
        self.sectionIndex = sectionIndex
        self._section = section
        self._recipeErrors = recipeErrors
        self._steps = State(initialValue: section.steps.wrappedValue?.array as? [RecipeStep] ?? [])
    }
    
    var body: some View {
        let errorString = RecipeFunctions.getSectionError(errors: self.recipeErrors, forSection: self.sectionIndex)
        Section {
            List {
                if let steps = self.$steps {
                    ForEach(steps, id: \.instruction) { step in
                       
                        ExpandableTextEditor(content: .init(step.instruction, ""))
                            .edgesIgnoringSafeArea(.bottom)
//                        TextField(text: .init(step.instruction, ""), label: {
//                            Text("label")
//                        })
//                        TextEditor(text: .init(step.instruction, ""))
//                            .lineSpacing(0)
//                            .fixedSize(horizontal: false, vertical: true)
//                            .scrollDisabled(true)
                           
//                        Text(step.instruction ?? "")
                    }
                    .onDelete(perform: self.deleteLine)
                    .id(self.section.title)
                }
                
                self.AddStepButton()
            }
        } header: {
            TextField("Title", text: .init(self.$section.title, ""))
        } footer: {
            Text(errorString)
                .foregroundColor(.red)
        }
    }
    
    @ViewBuilder
    private func AddStepButton() -> some View {
        Button {
//            let newSteps = self.section.steps?.mutableCopy() as? NSMutableOrderedSet
//            newSteps?.add(RecipeStep(context: self.viewContext))
//            self.section.steps = newSteps?.copy() as? NSOrderedSet ?? self.section.steps

            var newSteps = self.section.steps?.array as? [RecipeStep]
            newSteps?.append(RecipeStep(context: self.viewContext))
            self.section.steps = NSOrderedSet(array: newSteps ?? [])
            self.steps = newSteps ?? []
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
            var newSteps: [RecipeStep] = []
            let oldSteps = self.section.steps?.array as? [RecipeStep] ?? []
            for (index, step) in oldSteps.enumerated() {
                if !offsets.contains(index) {
                    newSteps.append(step)
                }
            }
            self.section.steps = NSOrderedSet(array: newSteps)
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        return RecipeEditor(recipe: TnyByteMocks.generateRandomRecipe(context: vc))
    }
}
