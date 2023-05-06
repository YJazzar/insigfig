//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    private var log = LoggerFactory("TnyByteView")

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false)]
    )
    var recipes: FetchedResults<RecipeRecord>

    @State private var refreshId = UUID()
    @State private var showSoftDeleted: Bool = false

    func onAppear() {
        // Force a re-render on the list because data could have changed (ex: recipe deleted)
        // self.refreshId = UUID()
    }

    var body: some View {
        NavigationView {
            ScrollView {
                self.RecipeListMainView()
            }.toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(self.showSoftDeleted ? "Hide del" : "Show Del") {
                        self.showSoftDeleted.toggle()
                    }
                }

                ToolbarItem {
                    NavigationLink {
                        RecipeEditor(recipe: nil)
                    } label: {
                        Image(systemName: "plus")
                        Text("New")
                    }
                }
                ToolbarItem {
                    Button("Random") {
                        _ = TnyByteMocks.generateRandomRecipe(
                            context: self.viewContext,
                            title: "Recipe \(DateUtils.compactPrintDate(Date.now))"
                        )
                    }
                }
            }
        }
        .id(self.refreshId)
        .onAppear(perform: self.onAppear)
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    func RecipeListMainView() -> some View {
        LazyVGrid(
            //            columns: [.init(.adaptive(minimum: 100, maximum: .infinity), spacing: 3)]
            columns: [GridItem(.flexible()), GridItem(.flexible())]
        ) {
            ForEach(self.recipes, id: \.self) { recipe in
                if self.isRecipeVisible(recipe: recipe) {
                    RecipeBlock(recipe: recipe)
                }
            }
        }
        .animation(.interactiveSpring(), value: 2)
    }

    // MARK: Helper functions

    func softDeleteRecipe(offsets: IndexSet) {
        withAnimation {
            // Get the recipes from the offsets and soft delete them
            offsets.map { recipes[$0] }.forEach { recipeToDelete in
                recipeToDelete.softDelete()
            }

            do {
                try viewContext.save()
                log.debug("Recipe soft deleted")
            } catch {
                log.error("Error while trying to soft delete a recipe. Check error view for callstack")
                let nsError = error as NSError
                _ = InSigError(title: "Could not soft delete recipe", msg: "Action was triggered by user", inner_err: String(describing: nsError))
            }
        }
    }

    func isRecipeVisible(recipe: RecipeRecord) -> Bool {
        return (recipe.isSoftDeleted() && self.showSoftDeleted) || !recipe.isSoftDeleted()
    }
}

struct TnyByteView_Previews: PreviewProvider {
    static var previews: some View {
        return
            TnyByteView()
                .addMockEnvObjects()
    }
}
