//
//  TnyByteView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import Combine
import CoreData
import SwiftUI

struct TnyByteView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var inSigSession: InSigSession
    private var log = LoggerFactory("TnyByteView")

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
                .refreshable {
                    self.refreshView()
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
                    self.refreshView()
                })
                .navigationDestination(for: InSigFigNavDests.self, destination: InSigFigNavigator.viewToNavigate)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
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
                                    self.refreshView()
                                }
                                Button("- rows") {
                                    self.viewData.rowsInNoImage = max(self.viewData.rowsInNoImage - 1, 0)
                                    self.refreshView()
                                }

                                Button("+ cols") {
                                    self.viewData.columns += 1
                                    self.refreshView()
                                }
                                Button("- cols") {
                                    self.viewData.columns = max(self.viewData.columns - 1, 0)
                                    self.refreshView()
                                }
                            },
                            label: {
                                Label("", systemImage: "ladybug")
                                    .foregroundColor(.green)
                            }
                        )
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            // Toggles showing deleted recipes
                            Button(self.viewData.showHidden ? "Hide del" : "Show Del") {
                                self.viewData.showHidden.toggle()
                                self.refreshView()

                                self.viewID = UUID()
                            }

                            // Creates a new recipe
                            NavigationLink {
                                RecipeEditor(recipe: nil)
                            } label: {
                                Image(systemName: "plus")
                                Text("New recipe")
                            }
                        } label: {
                            Label("", systemImage: "ellipsis.circle.fill")
                                .foregroundStyle(.tint)
                                .symbolRenderingMode(.hierarchical)
                        }
                    }

                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task {
                                let _ = await self.inSigSession.syncEngine.quickSync(.recipe)
                                Task { @MainActor in
                                    self.refreshView()
                                }
                            }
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
        self.viewData.refresh()
    }

    func softDeleteRecipe(offsets: IndexSet) {
        withAnimation {
            // Get the recipes from the offsets and soft delete them
//            offsets.map { self.recipes[$0] }.forEach { recipeToDelete in
//                recipeToDelete.softDelete()
//            }

            do {
                try self.viewContext.save()
                self.log.debug("Recipe soft deleted")
            } catch {
                self.log.error("Error while trying to soft delete a recipe. Check error view for callstack")
                let nsError = error as NSError
                _ = InSigError.create(
                    title: "Could not soft delete recipe",
                    msg: "Action was triggered by user",
                    inner_err: String(describing: nsError)
                )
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
