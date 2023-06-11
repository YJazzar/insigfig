//
//  RecipeLinkView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/6/23.
//

import SwiftUI

struct RecipeLinkView: View {
    @ObservedObject public var recipe: RecipeRecord
    public var onShouldRefresh: () -> Void

    var body: some View {
        NavigationLink(value: InSigFigNavDests.recipeViewer(recipe: self.recipe)) {
            self.LinkView()
        }
        .buttonStyle(.bordered)
        .contextMenu { RecipeContextMenu(recipe: self.recipe, onShouldRefresh: self.onShouldRefresh) }
    }

    @ViewBuilder
    private func LinkView() -> some View {
        // Make the text's width to be the max of what it can be
        let isSoftDeleted = self.recipe.isSoftDeleted()

        Text(self.recipe.title ?? "-")
            .foregroundColor(isSoftDeleted ? .red : .accentColor)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
    }
}

struct RecipeLinkView_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeLinkView(recipe: recipe, onShouldRefresh: {})
                .addMockEnvObjects(skipMockingData: true)
        }
    }
}
