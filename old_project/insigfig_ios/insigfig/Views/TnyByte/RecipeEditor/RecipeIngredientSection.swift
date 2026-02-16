//
//  RecipeIngredientSection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import SwiftUI

struct RecipeIngredientSection: View {
    /// The reflection object that stores all changes
    @EnvironmentObject private var recipeReflection: RecipeReflection
    @EnvironmentObject private var validationErrors: RecipeValidationError

    public var moveIngredients: (_ fromOffsets: IndexSet, _ toOffset: Int) -> Void
    public var deleteIngredient: (_ offsets: IndexSet) -> Void
    public var addIngredient: () -> Void

    var body: some View {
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
                        ) // .focused(self.$categoryIsFocused) TODO: does this still crash??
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
}
