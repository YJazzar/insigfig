//
//  RecipeContextMenu.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/7/23.
//

import SwiftUI

struct RecipeContextMenu: View {
    @Environment(\.managedObjectContext) private var viewContext
    @ObservedObject public var recipe: RecipeRecord
    public var onShouldRefresh: () -> Void

    var body: some View {
        NavigationLink(value: InSigFigNavDests.recipeEditor(recipe: recipe)) {
            Label("Edit", systemImage: "pencil")
        }

        if self.recipe.isSoftDeleted() {
            Button(action: self.undoSoftDelete) {
                Label("Undo delete", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive, action: self.hardDeleteRecipe) {
                Label("Permanently delete (TODO)", systemImage: "trash")
            }
        } else {
            Button(role: .destructive, action: self.softDeleteRecipe) {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func softDeleteRecipe() {
        self.recipe.softDelete()
        self.onShouldRefresh()
    }

    private func hardDeleteRecipe() {
        self.recipe.hardDelete()
        self.onShouldRefresh()
    }

    private func undoSoftDelete() {
        self.recipe.undoSoftDelete()
        self.onShouldRefresh()
    }
}

struct RecipeContextMenu_Previews: PreviewProvider {
    static var previews: some View {
        let vc = InSigfigPersistenceController.mockPreviewData().viewContext
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeContextMenu(recipe: recipe, onShouldRefresh: {})
                .addMockEnvObjects()
        }
    }
}
