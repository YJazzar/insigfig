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

    @FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Recipe.editTimeStamp, ascending: false)])
    var recipes: FetchedResults<Recipe>

    var body: some View {
        NavigationView {
            ZStack {
                VStack {
                    List {
                        ForEach(self.recipes, id: \.self) { recipe in
                            NavigationLink {
//                                RecipeEditor(recipe: recipe)
                                RecipeView(recipe: recipe)
                            } label: {
                                Text(recipe.title ?? "-")
                            }

                        }.onDelete(perform: self.deleteRecipe)
                    }
                }.toolbar {
                    ToolbarItem {
                        NavigationLink {
                            RecipeEditor(recipe: Recipe(entity: Recipe.entity(), insertInto: .none))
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
        }.navigationViewStyle(StackNavigationViewStyle())
    }

    func deleteRecipe(offsets: IndexSet) {
        withAnimation {
            offsets.map { recipes[$0] }.forEach(viewContext.delete)

            do {
                try viewContext.save()
                log.debug("Recipe deleted")
            } catch {
                log.error("Error while trying to delete a recipe. Check error view for callstack")
                let nsError = error as NSError
                _ = InSigError(title: "Could not delete recipe", msg: "Action was triggered by user", inner_err: String(describing: nsError))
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
