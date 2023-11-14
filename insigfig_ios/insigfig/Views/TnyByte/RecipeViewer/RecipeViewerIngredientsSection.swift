//
//  RecipeViewerIngredientsSection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/12/23.
//

import SwiftUI

extension RecipeViewer {
    struct IngredientsSection: View {
        @EnvironmentObject private var recipeRecord: RecipeRecord

        var body: some View {
            RecipeViewer.SubHeading("Ingredients")

            if let ingredients = self.recipeRecord.ingredients?.array as? [Ingredient] {
                ForEach(ingredients, id: \.self) { ingredient in
                    Text("\(ingredient.amount ?? "-"): \(ingredient.category?.name ?? "-")")
                }
                .padding([.leading], 15)
            } else {
                Text("No ingredients")
                    .foregroundColor(.red)
            }
        }
    }
}
