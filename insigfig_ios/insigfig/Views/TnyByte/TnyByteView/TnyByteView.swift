//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

/// All the navigation destinations supported by TnyByteView
public enum TnyByteNavDests: Hashable {
    case recipeViewer(recipe: RecipeRecord)
    case recipeEditor(recipe: RecipeRecord)
}

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    private var log = LoggerFactory("TnyByteView")

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false)]
    )
    var recipes: FetchedResults<RecipeRecord>

    @Namespace private var animation
    @StateObject private var viewData: TnyByteViewData = .init(sortedCategoryGroups: [])

    var body: some View {
        NavigationView {
            NavigationStack {
                ScrollView {
                    Button("save") {
                        print("has changes: \(self.viewContext.hasChanges)")
                        try? self.viewContext.save()
                    }
                    self.RecipeListMainView()

                    if self.viewData.isResorting {
                        ProgressView()
                    }
                }
                .task {
                    self.viewData.resortRecipes(recipes: self.recipes)
                }
                .refreshable {
                    print("refreshing with recipes: \(self.recipes)")
                    self.viewData.resortRecipes(recipes: self.recipes)
                }
                .gesture(MagnificationGesture().onEnded { amount in
                    if amount < 0 {
                        self.viewData.rowsInNoImage = max(self.viewData.rowsInNoImage - 1, 1)
                        self.viewData.columns = max(self.viewData.columns - 1, 1)
                    } else {
                        self.viewData.rowsInNoImage = self.viewData.rowsInNoImage + 1
                        self.viewData.columns = self.viewData.columns + 1
                    }
                    self.viewData.resortRecipes(recipes: recipes)
                })
                .navigationDestination(for: TnyByteNavDests.self, destination: self.ViewToNavigate)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button(self.viewData.showHidden ? "Hide del" : "Show Del") {
                            self.viewData.showHidden.toggle()
                            self.viewData.resortRecipes(recipes: self.recipes)
                        }
                    }
                    ToolbarItem(placement: .navigationBarLeading) {
                        Menu(
                            content: {
                                Button("+ rows") {
                                    self.viewData.rowsInNoImage = self.viewData.rowsInNoImage + 1
                                    self.viewData.resortRecipes(recipes: recipes)
                                }
                                Button("- rows") {
                                    self.viewData.rowsInNoImage = max(self.viewData.rowsInNoImage - 1, 0)
                                    self.viewData.resortRecipes(recipes: recipes)
                                }

                                Button("+ cols") {
                                    self.viewData.columns = self.viewData.columns + 1
                                    self.viewData.resortRecipes(recipes: recipes)
                                }
                                Button("- cols") {
                                    self.viewData.columns = max(self.viewData.columns - 1, 0)
                                    self.viewData.resortRecipes(recipes: recipes)
                                }
                            },
                            label: {
                                Label("", systemImage: "list.bullet")
                            }
                        )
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
                            try? self.viewContext.save()
                        }
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    func RecipeListMainView() -> some View {
        LazyVStack {
            ForEach(self.viewData.sortedCategoryGroups, id: \.category) { sortedCategory in
                Section {
                    self.CategorySectionList(category: sortedCategory)
                } header: {
                    Text(sortedCategory.category.name ?? "")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                Spacer(minLength: 35)
            }
        }.padding([.leading, .trailing], 5)
    }

    @ViewBuilder
    func CategorySectionList(category: TnyByteViewData.RecipeCategorySection) -> some View {
        ForEach(category.sortedCells, id: \.self) { row in
            HStack {
                ForEach(row, id: \.self) { cell in
                    switch cell {
                    case .hasImage(let recipe):
                        self.ImageCell(recipe: recipe)
                    case .noImageCell(let recipeStack):
                        self.NoImageCell(recipeStack: recipeStack)
                    case .none:
                        EmptyView()
                    }
                }
            }
        }
    }

    @ViewBuilder
    func ImageCell(recipe: RecipeRecord) -> some View {
        RecipeImageLinkView(recipe: recipe, onShouldRefresh: self.refreshView)
            .matchedGeometryEffect(id: recipe, in: self.animation)
    }

    @ViewBuilder
    func NoImageCell(recipeStack: [RecipeRecord]) -> some View {
        VStack {
            ForEach(recipeStack, id: \.self) { recipe in
                RecipeLinkView(recipe: recipe, onShouldRefresh: self.refreshView)
                    .matchedGeometryEffect(id: recipe, in: self.animation)
            }
        }
    }

    /// Retrieves the correct view to push to the NavigationStack based on the destination
    @ViewBuilder
    func ViewToNavigate(_ destination: TnyByteNavDests) -> some View {
        switch destination {
        case .recipeEditor(let recipe):
            RecipeEditor(recipe: recipe)

        case .recipeViewer(recipe: let recipe):
            RecipeView(recipe: recipe)
        }
    }

    // MARK: Helper functions

    func refreshView() {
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
}

struct TnyByteView_Previews: PreviewProvider {
    static var previews: some View {
        return
            TnyByteView()
                .addMockEnvObjects()
    }
}
