//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import Combine
import CoreData
import SwiftUI

var thing: AnyCancellable?

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var inSigSession: InSigSession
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
                    self.recipeListMainView()
                        .id(self.viewID)

                    if self.viewData.isResorting {
                        ProgressView()
                    }
                }
//                .onAppear {
//                    thing = self.recipes.publisher.print().sink(receiveCompletion: {
//                        print("received completion: \($0)")
//                    }, receiveValue: {
//                        print("received value: \($0)")
//                    })
//                }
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
                        self.viewData.rowsInNoImage += 1
                        self.viewData.columns += 1
                    }
                    self.viewData.resortRecipes(recipes: self.recipes)
                })
                .navigationDestination(for: InSigFigNavDests.self, destination: InSigFigNavigator.viewToNavigate)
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
                                    self.viewData.rowsInNoImage += 1
                                    self.viewData.resortRecipes(recipes: self.recipes)
                                }
                                Button("- rows") {
                                    self.viewData.rowsInNoImage = max(self.viewData.rowsInNoImage - 1, 0)
                                    self.viewData.resortRecipes(recipes: self.recipes)
                                }

                                Button("+ cols") {
                                    self.viewData.columns += 1
                                    self.viewData.resortRecipes(recipes: self.recipes)
                                }
                                Button("- cols") {
                                    self.viewData.columns = max(self.viewData.columns - 1, 0)
                                    self.viewData.resortRecipes(recipes: self.recipes)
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
                        Button {
                            self.inSigSession.syncEngine.quickSync(onComplete: { _ in
                                self.viewData.resortRecipes(recipes: self.recipes)
                            })
                        } label: {
                            Label("Sync", systemImage: "arrow.2.circlepath")
                        }
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    func recipeListMainView() -> some View {
//        LazyVStack {
//            ForEach(self.recipes, id: \.self) { recipe in
//                RecipeLinkView(recipe: recipe, onShouldRefresh: self.refreshView)
//                    .matchedGeometryEffect(id: recipe, in: self.animation)
//                Spacer(minLength: 15)
//            }
//        }.padding([.leading, .trailing], 5)
        LazyVStack {
            ForEach(self.viewData.sortedCategoryGroups, id: \.category) { sortedCategory in
                Section {
                    self.categorySectionList(category: sortedCategory)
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
    func categorySectionList(category: TnyByteViewData.RecipeCategorySection) -> some View {
        ForEach(category.sortedCells, id: \.self) { row in
            HStack {
                ForEach(row, id: \.self) { cell in
                    switch cell {
                    case .hasImage(let recipe):
                        self.imageCell(recipe: recipe)
                    case .noImageCell(let recipeStack):
                        self.noImageCell(recipeStack: recipeStack)
                    case .none:
                        EmptyView()
                    }
                }
            }
        }
    }

    @ViewBuilder
    func imageCell(recipe: RecipeRecord) -> some View {
        RecipeImageLinkView(recipe: recipe, onShouldRefresh: self.refreshView)
            .matchedGeometryEffect(id: recipe, in: self.animation)
    }

    @ViewBuilder
    func noImageCell(recipeStack: [RecipeRecord]) -> some View {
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
            offsets.map { self.recipes[$0] }.forEach { recipeToDelete in
                recipeToDelete.softDelete()
            }

            do {
                try self.viewContext.save()
                self.log.debug("Recipe soft deleted")
            } catch {
                self.log.error("Error while trying to soft delete a recipe. Check error view for callstack")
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
