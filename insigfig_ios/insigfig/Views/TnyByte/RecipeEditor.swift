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
    @ObservedObject private var originalRecipe: Recipe
    
    /// Recipe input  fields
    @State private var title: String
    @State private var category: CategoryDef?
    @State private var sections: [RecipeSection]
    @State private var ingredients: [Ingredient]
    @State private var thumbnail: UIImage?
    @State private var showSaveAlert: Bool
    @State private var showUnknownSaveError: Bool = false
    
    init(recipe: Recipe) {
        self._showSaveAlert = .init(initialValue: false)
        
        // Copy over all the properties
        self._originalRecipe = .init(initialValue: recipe)
        self._title = convertState(val: recipe.title, defaultVal: "")
        self._sections = convertState(val: recipe.sections?.array as? [RecipeSection], defaultVal: [])
        self._ingredients = convertState(val: recipe.ingredients?.allObjects as? [Ingredient], defaultVal: [])
        self._category = convertState(val: recipe.category, defaultVal: nil)
        
        // ... and the image if it exists
        if let img = recipe.thumbnail {
            self._thumbnail = .init(initialValue: UIImage(data: img))
        }
        
        self._category = convertState(val: recipe.category, defaultVal: nil)
        
        self.ingredients.forEach { ingredient in
            ingredient.amount = ingredient.amount ?? ""
            ingredient.name = ingredient.name ?? ""
        }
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
                
                    ForEach(self.sections, id: \.self) { section in
                        RecipeSectionEditView(section: section)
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
    }
    
    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        Group {
            TextField("Recipe name", text: self.$title)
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
        
        // If this is a new recipe, then create a new object for it,
        // otherwise re-use the existing recipe object
        let targetRecipeObj = self.originalRecipe ?? Recipe(context: self.viewContext)
        
        // Try to save
        let result = RecipeFunctions.mergeAndInsertInto(
            vc: self.viewContext,
            record: targetRecipeObj,
            title: self.title,
            thumbnail: self.thumbnail,
            ingredients: self.ingredients,
            sections: self.sections
        )
        
        // Handle the result
        switch result {
        case .success:
            // Dismiss the view if it was a-okay
            self.presentation.wrappedValue.dismiss()
            
        case .validationFailed(let errors):
            // Show validation errors
            self.logger.debug(String(describing: errors))
            // Inform user that an error occurred
            self.showUnknownSaveError = true
            
        case .noOp, .saveFailed:
            // Inform user that an error occurred
            self.showUnknownSaveError = true
        }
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
            List {
                ForEach(self.steps, id: \.instruction) { step in
                    //                ExpandableTextEditor(content: .init(step.instruction, ""))
                    //                    .edgesIgnoringSafeArea(.bottom)
                    Text(step.instruction ?? "")
                }.id(self.title)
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
