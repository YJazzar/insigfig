//
//  InSigFigNavigator.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 6/4/23.
//

import SwiftUI

/// All the navigation destinations supported by InSigFig
public enum InSigFigNavDests: Hashable {
    case recipeViewer(recipe: RecipeRecord)
    case recipeEditor(recipe: RecipeRecord?)
}

enum InSigFigNavigator {
    /// Retrieves the correct view to push to the NavigationStack based on the destination
    @ViewBuilder
    static func viewToNavigate(_ destination: InSigFigNavDests) -> some View {
        switch destination {
        case .recipeEditor(let recipe):
            RecipeEditor(recipe: recipe)

        case .recipeViewer(recipe: let recipe):
            RecipeViewer(recipe: recipe)
        }
    }
}
