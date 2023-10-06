//
//  RecipeEditor.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 2/12/23.
//

import PhotosUI
import PopupView
import SwiftUI

// func convertState<T>(val: T?, defaultVal: T) -> State<T> {
//    return State<T>(initialValue: val ?? defaultVal)
// }

struct RecipeEditor: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation
    private let logger = LoggerFactory("RecipeEditor")
    
    /// Contains the view context the recipe should be saved to. Entity will be reused on every save
    /// (to avoid creating duplicate recipes in the db)
    @State private var targetRecipe: RecipeRecord?
    
    // Stores the initial state of the recipe in case we need to revert back to it
    // Okay to use @State because we don't expect the object to change
    @State private var originalRecipeReflection: RecipeReflection?
    @State private var isNewRecipeBeingCreated: Bool
    
    /// The reflection object that stores all changes
    @StateObject private var recipeReflection: RecipeReflection
    
    // State related to validation state and error popups
    @State private var showSaveAlert: Bool
    @State private var showUnknownSaveError: Bool = false
    @State private var showFixValidationErrors: Bool = false
    @State private var validationErrors: RecipeValidationError = .init()
    
    // State related to section deletion
    @State private var showSectionReorderSheet: Bool = false
    @State private var sectionsToDelete: IndexSet? = nil
    @State private var showSectionDeleteConfirm: Bool = false
    @State private var showCouldNotLoadImageAlert: Bool = false
    
    // State related to photo picker things
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var photoURL: URL?
    @State private var showThumbnailActionSelection: Bool = false
    @State private var isPhotoPickerPresented: Bool = false
    
    @FocusState private var categoryIsFocused
    
    init(recipe: RecipeRecord?) {
        self._showSaveAlert = .init(initialValue: false)
        self._targetRecipe = .init(initialValue: recipe)
        self._isNewRecipeBeingCreated = .init(initialValue: recipe == nil)
        
        // Create the reflection objects
        self._recipeReflection = StateObject(wrappedValue: RecipeReflection.createReflection(srcRecipe: recipe))
        if let recipe = recipe {
            self._originalRecipeReflection = .init(initialValue: RecipeReflection.createReflection(srcRecipe: recipe))
        }
    }
    
    var body: some View {
        // Don't ask me why GeometryReader() is needed here (╯°□°)╯︵ ┻━┻
        // JKJKJK. The GeometryReader is needed for popupView to work correctly
        // (needs it to read the frame and know where to place its own view)
        GeometryReader { _ in
            
            Form {
                self.RecipeHeaderInfo()
                self.RecipeCategory()
                        
                List {
                    self.IngredientsSection()
                            
                    if let sectionErrors = self.validationErrors.sectionErrors[nil]?.joined(separator: ", ") {
                        Text(sectionErrors)
                            .foregroundColor(.red)
                    }
                            
                    ForEach(Array(zip(self.$recipeReflection.sections.indices, self.recipeReflection.sections)), id: \.0) { index, section in
                        RecipeSectionEditView(sectionIndex: index, section: section, recipeErrors: self.$validationErrors)
                    }
                    .id("SectionContainer")
                }
                        
                Section {
                    Button("Add Section") {
                        self.recipeReflection.sections.append(RecipeReflection.SectionReflection())
                    }
                            
                    Button("Reorder sections") {
                        self.showSectionReorderSheet = true
                    }
                }
                Section {
                    Button("Save \(String(describing: self.targetRecipe?.objectID))", action: {
                        self.saveRecipe()
                    })
                }
            }
            
            .scrollDismissesKeyboard(.interactively)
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
                    self.revertChanges()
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
        }.sheet(isPresented: self.$showSectionReorderSheet, content: self.SectionReorderSheet)
    }

    // MARK: ThumbnailButton

    @ViewBuilder
    func ThumbnailButton() -> some View {
        // Add the button responsible for changing the image
        Button(action: {
            // If there is no image, then let users pick immediately
            if self.recipeReflection.thumbnail.fileName == nil, self.recipeReflection.thumbnail.imageData == nil {
                self.isPhotoPickerPresented = true
                return
            }
            // Otherwise ask them what to do
            self.showThumbnailActionSelection = true
        }, label: {
            self.ThumbnailImage()
        })
        .photosPicker(
            isPresented: self.$isPhotoPickerPresented,
            selection: self.$photoPickerItem,
            matching: .images, photoLibrary: .shared()
        )
        .confirmationDialog(
            "Choose what to do",
            isPresented: self.$showThumbnailActionSelection
        ) {
            Button("Choose new image") {
                self.isPhotoPickerPresented = true
            }

            Button("Remove image", role: .destructive) {
                self.recipeReflection.thumbnail.removeThumbnail()
            }

        }.textCase(nil)
        .onChange(of: self.photoPickerItem) { newItem in
            // Based on the PhotosPickerItem object, fetch the PHAsset for it
            var fetchedAsset: PHAsset?
            if let newItem, let localID = newItem.itemIdentifier {
                let result = PHAsset.fetchAssets(withLocalIdentifiers: [localID], options: nil)
                fetchedAsset = result.firstObject
            }

            // If the image wasn't fetched, display an error and return
            guard let fetchedAsset else { self.showCouldNotLoadImageAlert = true; return }
            self.recipeReflection.thumbnail.setThumbnail(withAsset: fetchedAsset)
        }
    }
    
    // MARK: ThumbnailImage

    @ViewBuilder
    func ThumbnailImage() -> some View {
        // Show the image (if it exists)
        if let uiImage = self.recipeReflection.thumbnail.imageData {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .clipped()
                .frame(width: 110, height: 110, alignment: .center)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.gray, lineWidth: 1))
                .padding(5)
        } else {
            Image(systemName: "photo")
                .resizable()
                .imageScale(.large)
                .scaledToFit()
                .padding()
                .frame(width: 110, height: 110, alignment: .center)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.gray, lineWidth: 3))
                .padding(5)
        }
    }
    
    // MARK: RecipeHeaderInfo
    
    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        // Hack warning: I'm putting the stuff in the header to escape the ugly form styling
        Section {} header: {
            HStack(alignment: .center) {
                self.ThumbnailButton()
                
                // Add a text element for the name, and any errors that we should show
                VStack(alignment: .leading) {
                    ExpandableTextEditor(content: self.$recipeReflection.title, placeholder: "Recipe Name")
                    let nameErrors: String = self.validationErrors.titleError.joined(separator: ", ")
                    if nameErrors != "" {
                        Text(nameErrors)
                            .foregroundColor(.red)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .listRowInsets(EdgeInsets())
        }
    }
    
    // MARK: RecipeCategory
    
    @ViewBuilder
    func RecipeCategory() -> some View {
        Section {
            // Add the category selector
            CategorySelector(
                categoryDesc: .TB_RecipeCategory,
                categoryInput: self.$recipeReflection.category,
                ghostText: "Category",
                searchSheetTitle: "Recipe Category"
            ).focused(self.$categoryIsFocused)
                
        } header: {
            Text("Category")
        } footer: {
            // Add any errors found
            Group {
                let categoryErrors: String = self.validationErrors.categoryError.joined(separator: ", ")
                Text(categoryErrors)
                    .foregroundColor(.red)
            }
        }
    }
    
    // MARK: IngredientsSection
    
    @ViewBuilder
    func IngredientsSection() -> some View {
        Section {
            let zippedIngredients = zip(self.$recipeReflection.ingredients.indices, self.$recipeReflection.ingredients)
            ForEach(Array(zippedIngredients), id: \.1.wrappedValue.stableId) { index, ingredient in
                VStack(alignment: .leading) {
                    HStack {
                        TextField("Amnt", text: ingredient.amount)
                            .fixedSize(horizontal: true, vertical: false)
                        Divider()
                         
                        CategorySelector(
                            categoryDesc: .TB_RecipeIngredient,
                            categoryInput: ingredient.category,
                            ghostText: "Ingredient",
                            searchSheetTitle: "Ingredient Category"
                        ).focused(self.$categoryIsFocused)
                    }
                    if let errorText = self.validationErrors.ingredientErrors[index]?.joined(separator: ", ") {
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
                if let errorText = self.validationErrors.ingredientErrors[nil]?.joined(separator: ", ") {
                    Text(errorText)
                        .foregroundColor(.red)
                }
            }
        }
    }
    
    // MARK: SectionReorderSheet
    
    @ViewBuilder
    func SectionReorderSheet() -> some View {
        NavigationView {
            VStack(alignment: .leading) {
                List {
                    Section {
                        ForEach(self.recipeReflection.sections, id: \.stableId) { section in
                            Text(section.title)
                        }
                        .onMove(perform: self.moveSection)
                        .onDelete(perform: { indexSet in
                            // Store the index set and confirm if the section should really be deleted
                            self.sectionsToDelete = indexSet
                            self.showSectionDeleteConfirm = true
                        })
                        .environment(\.editMode, .constant(EditMode.active))
                        .id("SectionContainer")
                    } header: {
                        Text("Drag and drop to re-order sections")
                            .textCase(nil) // Otherwise the title will be all caps
                    }
                }
            }
            .confirmationDialog(
                Text("Are you sure?"),
                isPresented: self.$showSectionDeleteConfirm,
                actions: {
                    Button("Delete", role: .destructive) {
                        withAnimation {
                            if let sectionToDelete = self.sectionsToDelete {
                                self.deleteSection(offsets: sectionToDelete)
                                self.sectionsToDelete = nil
                            }
                        }
                    }
                    Button("Cancel", role: .cancel) {
                        self.sectionsToDelete = nil
                    }
                }
            )
            .navigationBarItems(trailing:
                Button("Done", action: {
                    self.showSectionReorderSheet = false
                })
            )
            .navigationBarTitle("Edit Sections", displayMode: .inline)
        }
    }
    
    // MARK: Editor helper functions
    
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
    
    func moveSection(fromOffsets: IndexSet, toOffset: Int) {
        self.recipeReflection.sections.move(fromOffsets: fromOffsets, toOffset: toOffset)
        self.revalidate()
    }
    
    func deleteSection(offsets: IndexSet) {
        withAnimation {
            var newSections: [RecipeReflection.SectionReflection] = []
            for (index, section) in zip(self.recipeReflection.sections.indices, self.recipeReflection.sections) {
                if !offsets.contains(index) {
                    newSections.append(section)
                }
            }
            self.recipeReflection.sections = newSections
            self.revalidate()
        }
    }
    
    /// This function is used to update the view's validation errors whenever it is deemed necessary
    func revalidate() {
        self.validationErrors = RecipeFunctions.validateRecipe(reflection: self.recipeReflection)
    }
    
    func saveRecipe() {
        self.logger.info("Click: Recipe editor saved")
        self.categoryIsFocused = false // otherwise a crash happens.... (╯°□°)╯︵ ┻━┻
        
        // Default in a new recipe object if necessary, then save off the new entity reference to the view
        self.targetRecipe = self.targetRecipe ?? RecipeRecord(context: self.viewContext)
      
        // Try to save
        let result: RecipeSaveStatus = RecipeFunctions.mergeAndInsertInto(
            vc: self.viewContext,
            record: self.targetRecipe!,
            reflection: self.recipeReflection
        )
        
        self.handleSaveStatus(saveStatus: result)
    }
    
    func revertChanges() {
        self.logger.info("Reverting recipe changes")
        self.categoryIsFocused = false // otherwise a crash happens.... (╯°□°)╯︵ ┻━┻
        
        // If this is a new recipe, then delete the object and move on with life
        if self.isNewRecipeBeingCreated {
            if let targetRecipe = self.targetRecipe {
                self.viewContext.delete(targetRecipe)
            }
            return
        }
        
        // Otherwise, revert the changes using the old reflection
        guard let originalRecipe = self.originalRecipeReflection else { return }
        guard let targetRecipe = self.targetRecipe else { return }
        
        // Try to save
        let result: RecipeSaveStatus = RecipeFunctions.revertToReflection(
            vc: self.viewContext,
            record: targetRecipe,
            oldReflection: originalRecipe
        )
        
        self.handleSaveStatus(saveStatus: result)
    }
    
    func handleSaveStatus(saveStatus: RecipeSaveStatus) {
        // Handle the result
        switch saveStatus {
        case .success:
            // Dismiss the view if it was a-okay
            self.presentation.wrappedValue.dismiss()
            self.validationErrors = RecipeValidationError()
            
        case .validationFailed(let errors):
            // Show validation errors
            self.logger.debug(String(describing: errors))
            withAnimation {
                // Inform user that an error occurred
                self.validationErrors = errors
                self.showFixValidationErrors = true
            }
            
        case .saveFailed:
            // Inform user that an error occurred
            self.showUnknownSaveError = true
            self.logger.error("Unknown error occurred while saving recipe.")
            self.logger.error("Recipe's SaveStatus: \(String(describing: saveStatus))")
        }
    }
}

// MARK: RecipeSectionEditView

struct RecipeSectionEditView: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    public var sectionIndex: Int
    @ObservedObject public var section: RecipeReflection.SectionReflection
    @Binding public var recipeErrors: RecipeValidationError
   
//    init(sectionIndex: Int, section: RecipeReflection.SectionReflection, recipeErrors: RecipeValidationError) {
//        self.sectionIndex = sectionIndex
//        self.section = section
//        self.recipeErrors = recipeErrors
//
//        if sectionIndex == 0, section.title.isEmpty {
//            section.title = "Instructions"
//        }
//    }
    
    var body: some View {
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
            if let errorString = self.recipeErrors.sectionErrors[sectionIndex]?.joined(separator: ", ") {
                Text(errorString)
                    .foregroundColor(.red)
            }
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
        return RecipeEditor(recipe: nil).addMockEnvObjects()
        
//        PersistenceController.mockPreviewData()
//        let vc = PersistenceController.getViewContext()
//        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)
//        do {
//            try vc.save()
//        } catch {}
//
//        return RecipeEditor(recipe: recipe).addMockEnvObjects(skipMockingData: true)
    }
}
