//
//  RecipeViewerTitle.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/12/23.
//

import SwiftUI

struct RecipeViewerTitle: View {
    @EnvironmentObject private var recipeRecord: RecipeRecord

    var body: some View {
        Text(recipeRecord.title ?? "-")
            .font(.title)
            .foregroundColor(.accentColor)

        Text(recipeRecord.category?.name ?? "-")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
