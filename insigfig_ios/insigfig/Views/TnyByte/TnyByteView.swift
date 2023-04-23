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

    func onAppear() {
        // Force a re-render on the list because data could have changed (ex: recipe deleted)
        self.refreshId = UUID()
    }

    var body: some View {
        NavigationView {
            ZStack {
                VStack {
                    List {
                        ForEach(self.recipes, id: \.self) { recipe in
                            if !recipe.isSoftDeleted() {
                                NavigationLink {
                                    // RecipeEditor(recipe: recipe)
                                    RecipeView(recipe: recipe)
                                } label: {
                                    Text(recipe.title ?? "-")
                                }
                            }

                        }.onDelete(perform: self.deleteRecipe)
                    }.id(self.refreshId)
                }.toolbar {
                    ToolbarItem {
                        NavigationLink {
                            RecipeEditor(recipe: nil)
                        } label: {
                            Image(systemName: "plus")
                            Text("New")
                        }
                    }
                    ToolbarItem {
                        Button("Random gen") {
                            randomGenerate(vc: self.viewContext)
                        }
                    }
                }
            }
        }
        .onAppear(perform: self.onAppear)
        .navigationViewStyle(StackNavigationViewStyle())
    }

    func deleteRecipe(offsets: IndexSet) {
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
}

func randomGenerate(vc: NSManagedObjectContext) {
    _ = TnyByteMocks.generateRandomRecipe(
        context: vc,
        title: "Recipe \(DateUtils.compactPrintDate(Date.now))",
        categoryName: "category"
    )

    do {
        try vc.save()
    } catch {}
}

struct TnyByteView_Previews: PreviewProvider {
    static var previews: some View {
        let vc = PersistenceController.preview.container.viewContext
        randomGenerate(vc: vc)

        return
            TnyByteView()
                .environmentObject(KratosClient()).environmentObject(UserSettings())
                .environmentObject(UserInfo())
                .environment(\.managedObjectContext, vc)
    }
}
