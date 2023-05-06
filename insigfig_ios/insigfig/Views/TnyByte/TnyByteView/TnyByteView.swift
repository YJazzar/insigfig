//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

class TnyByteSortedData: ObservableObject {
    class RecipeCategoryGroup: ObservableObject {
        @Published public var category: CategoryRecord
        @Published public var recipesWithImages: [RecipeRecord]
        @Published public var recipesWithNoImages: [RecipeRecord]

        init(category: CategoryRecord) {
            self.category = category
            self.recipesWithImages = []
            self.recipesWithNoImages = []
        }

        func addRecipe(recipe: RecipeRecord) {
            if recipe.thumbnail != nil {
                self.recipesWithImages.append(recipe)
            } else {
                self.recipesWithNoImages.append(recipe)
            }
        }
    }

    @Published public var sortedCategoryGroups: [RecipeCategoryGroup]
    @Published public var isLoading: Bool = true

    init(sortedCategoryGroups: [RecipeCategoryGroup]) {
        self.sortedCategoryGroups = sortedCategoryGroups
    }

    func resortRecipes(recipes: FetchedResults<RecipeRecord>) {
        print("Starting sort")
        self.isLoading = true
        self.sortedCategoryGroups = []

        // Create a map where we sort the recipes within each category group
        // (We don't yet sort across category groups
        var map: [CategoryRecord: RecipeCategoryGroup] = [:]
        for recipe in recipes {
            guard let category = recipe.category else { continue }
            print("category: \(category.name), recipe: \(recipe.objectID)")
            if map[category] == nil {
                map[category] = RecipeCategoryGroup(category: category)
            }
            map[category]?.addRecipe(recipe: recipe)
        }

        print(map)

        // Now sort the category groups and add save the data to the class properties
        let sortedCategories = map.keys.sorted(by: { lhs, rhs in (lhs.name ?? "") > (rhs.name ?? "") })
        for category in sortedCategories {
            guard let sortedRecipeGroup = map[category] else { continue }
            self.sortedCategoryGroups.append(sortedRecipeGroup)
        }
        print("finished sorting")
        self.isLoading = false

        print(String(describing: self))
    }
}

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    private var log = LoggerFactory("TnyByteView")

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false)]
    )
    var recipes: FetchedResults<RecipeRecord>

    @State private var showSoftDeleted: Bool = false
    @StateObject private var viewData: TnyByteSortedData = .init(sortedCategoryGroups: [])

    var body: some View {
        NavigationView {
            ScrollView {
                if self.viewData.isLoading {
                    ProgressView()
                }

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
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear(perform: { self.recipeListUpdated() })
//        .onReceive(self.recipes.publisher, perform: { _ in self.recipeListUpdated() })
        .onChange(of: self.recipes.count, perform: { _ in self.recipeListUpdated() })
//        .onChange(of: self.recipes, perform: self.recipeListUpdated)
    }

    @ViewBuilder
    func RecipeListMainView() -> some View {
        LazyVGrid(
            //            columns: [.init(.adaptive(minimum: 100, maximum: .infinity), spacing: 3)]
            columns: [GridItem(.flexible()), GridItem(.flexible())]
        ) {
            ForEach(self.viewData.sortedCategoryGroups, id: \.category) { sortedCategory in
                self.CategorySectionList(category: sortedCategory)

            }.border(.red)
        }
    }

    @ViewBuilder
    func CategorySectionList(category: TnyByteSortedData.RecipeCategoryGroup) -> some View {
        ForEach(category.recipesWithImages, id: \.self) { recipe in
            if self.isRecipeVisible(recipe: recipe) {
                RecipeImageLinkView(recipe: recipe)
            }
        }
        ForEach(category.recipesWithNoImages, id: \.self) { recipe in
            if self.isRecipeVisible(recipe: recipe) {
                Text("\(recipe.objectID)" ?? "-")
                    .foregroundColor(.white)
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .padding([.bottom, .top], 5)
                    .background {
                        // add a linear gradient. The bottom is black (with 50% transparency) and the top is black (with 100% transparency)
                        LinearGradient(colors: [Color(white: 0, opacity: 0.5), Color(white: 0, opacity: 0)], startPoint: .bottom, endPoint: .top)
                            .foregroundColor(Color(white: 0.1, opacity: 0.4))
                            .cornerRadius(10, corners: [.bottomLeft, .bottomRight])
                    }
            }
        }
    }

    // MARK: Helper functions

    func recipeListUpdated() {
        self.viewData.resortRecipes(recipes: self.recipes)
    }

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
