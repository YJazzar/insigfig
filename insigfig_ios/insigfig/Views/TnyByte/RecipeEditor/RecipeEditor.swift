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
    @EnvironmentObject var inSigOverlays: InSigOverlays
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
    @State private var validationErrors: RecipeValidationError = .init()

    // State related to section deletion
    @State private var showSectionReorderSheet: Bool = false

    @FocusState private var categoryIsFocused

    init(recipe: RecipeRecord?) {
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
                RecipeHeaderField()

                RecipeAssetEditView()

                List {
                    RecipeIngredientSection(
                        moveIngredients: self.moveIngredients,
                        deleteIngredient: self.deleteIngredient,
                        addIngredient: self.addIngredient
                    )

                    // Show general errors?
                    if let sectionErrors = self.validationErrors.sectionErrors[nil]?.joined(separator: ", ") {
                        Text(sectionErrors)
                            .foregroundColor(.red)
                    }

                    ForEach(Array(zip(self.$recipeReflection.sections.indices, self.recipeReflection.sections)), id: \.0) { index, section in
                        RecipeSectionEditView(sectionIndex: index, section: section, recipeErrors: self.$validationErrors)
                    }
                    .id("SectionContainer") // TODO: is this needed?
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
                    Button("Save", action: {
                        self.saveRecipe()
                    })
                }
            }
            .sheet(isPresented: self.$showSectionReorderSheet, content: {
                RecipeSectionReorderSheet(
                    showSectionReorderSheet: self.$showSectionReorderSheet,
                    moveSection: self.moveSection,
                    deleteSections: self.deleteSections
                )
            })
            .environmentObject(self.recipeReflection)
            .environmentObject(self.validationErrors)
            .scrollDismissesKeyboard(.interactively)
            .navigationBarBackButtonHidden(true)
            .navigationTitle("Edit recipe")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: self.onDismissRecipeEditorBackButton) {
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
        }
    }

    func onDismissRecipeEditorBackButton() {
        self.logger.debug("Click: Back button in recipe editor")
        Task {
            let result = await self.inSigOverlays.showAlert(using: InSigAlerts.ExitWithoutSaving())
            switch result {
            case .cancel:
                logger.debug("Click: Cancel was clicked. User is back in the editor")

            case .dontSave:
                logger.debug("Click: Recipe editor closed without saving.")
                self.revertChanges()
                self.presentation.wrappedValue.dismiss()

            case .save:
                self.saveRecipe()
            }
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

    func deleteSections(_ offsets: IndexSet) {
        let enumeratedSections = zip(self.recipeReflection.sections.indices, self.recipeReflection.sections)
        withAnimation {
            var newSections: [RecipeReflection.SectionReflection] = []
            for (index, section) in enumeratedSections where !offsets.contains(index) {
                newSections.append(section)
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
                self.inSigOverlays.showToast(using: InSigToasts.FixValidationErrors())
            }

        case .saveFailed:
            // Inform user that an error occurred
            self.inSigOverlays.showToast(using: InSigToasts.UnknownSaveError())
            self.logger.error("Unknown error occurred while saving recipe.")
            self.logger.error("Recipe's SaveStatus: \(String(describing: saveStatus))")
        }
    }
}

struct RecipeEditor_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)
        do {
            try vc.save()
        } catch {}

        return Group {
            RecipeEditor(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
                .previewDisplayName("RecipeEditor: with data")

            RecipeEditor(recipe: nil)
                .addMockEnvObjects(skipMockingData: true)
                .previewDisplayName("RecipeEditor: new recipe")
        }
    }
}
