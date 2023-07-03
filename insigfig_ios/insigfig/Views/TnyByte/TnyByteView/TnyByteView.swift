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

    @Namespace private var animation
    @StateObject private var viewData: TnyByteViewData = .init(sortedCategoryGroups: [])
    @State private var viewID = UUID()

    var body: some View {
        NavigationView {
            NavigationStack {
                ScrollView {
                    self.RecipeListMainView()
                        .id(self.viewID)

                    if self.viewData.isResorting {
                        ProgressView()
                    }
                }
                .task {
                    self.viewData.resortRecipes(recipes: self.recipes)
                }
                .refreshable {
                    self.viewData.resortRecipes(recipes: self.recipes)
                    self.viewID = UUID()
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
                .navigationDestination(for: InSigFigNavDests.self, destination: InSigFigNavigator.ViewToNavigate)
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
                                Button("Gen random recipe") {
                                    _ = TnyByteMocks.generateRandomRecipe(
                                        context: self.viewContext,
                                        title: "Recipe \(DateUtils.compactPrintDate(Date.now))"
                                    )
                                    try? self.viewContext.save()
                                }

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
                                Label("", systemImage: "ladybug")
                                    .foregroundColor(.green)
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
                        Button("Sync") {
                            let backgroundContext = PersistenceController.getNewBackgroundContext()
                            Task {
                                let response = await SyncActions.quickSyncRecordDeltas(backgroundContext: backgroundContext)
                                var result = String(describing: response)

//                                await MainActor.run {
                                self.viewData.resortRecipes(recipes: self.recipes)
//                                }
                            }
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
