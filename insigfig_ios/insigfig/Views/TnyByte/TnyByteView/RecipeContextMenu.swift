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

    var body: some View {
        NavigationLink(value: TnyByteNavDests.recipeEditor(recipe: recipe)) {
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
    }

    private func hardDeleteRecipe() {
        self.recipe.hardDelete()
    }

    private func undoSoftDelete() {
        self.recipe.undoSoftDelete()
    }
}

struct RecipeContextMenu_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeContextMenu(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
        }
    }
}
