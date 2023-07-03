//
//  RecipeBlock.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/5/23.
//

import SwiftUI

struct RecipeImageLinkView: View {
    @ObservedObject public var recipe: RecipeRecord
    @State private var recipeThumbnailData: UIImage? = nil
    public var onShouldRefresh: () -> Void

    var body: some View {
        NavigationLink(value: InSigFigNavDests.recipeViewer(recipe: self.recipe)) {
            self.RecipeBlockWithImage()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100)
                .contextMenu { RecipeContextMenu(recipe: self.recipe, onShouldRefresh: self.onShouldRefresh) }
        }
        .onAppear { self.recipeWasChanged(to: self.recipe) }
        .onChange(of: self.recipe) { newRecipe in
            self.recipeWasChanged(to: newRecipe)
        }
    }

    @ViewBuilder
    private func RecipeBlockWithImage() -> some View {
        ZStack(alignment: .bottom) {
            self.ThumbnailImage()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity) // Fill as much space as the image can
                .clipped()
                .cornerRadius(10)
                .shadow(color: Color.primary.opacity(0.3), radius: 1)

            RecipeLinkTitleView(recipe: self.recipe)
                .frame(minWidth: 0, maxWidth: .infinity)
                .padding([.bottom, .top], 5)
                .background {
                    // add a linear gradient. The bottom is black (with 40% transparency) and the top is black (with 100% transparency)
                    LinearGradient(colors: [Color(white: 0, opacity: 1), Color(white: 0, opacity: 0)], startPoint: .bottom, endPoint: .top)
                        .foregroundColor(Color(white: 0.1, opacity: 0.4))
                        .cornerRadius(10, corners: [.bottomLeft, .bottomRight])
                }
        }
    }

    @ViewBuilder
    private func ThumbnailImage() -> some View {
        if let image = self.recipeThumbnailData {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Image(systemName: "exclamationmark.octagon")
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }

    func recipeWasChanged(to recipe: RecipeRecord) {
        // Get the image data first
        if let asset = recipe.thumbnail, let data = TnyByteAsset.getAssetData(asset: asset) {
            print(data)
            print(asset)
            self.recipeThumbnailData = UIImage(data: data)
        }
    }
}

struct RecipeImageLinkView_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)
        try? vc.save()

        return NavigationView {
            RecipeImageLinkView(recipe: recipe, onShouldRefresh: {})
                .addMockEnvObjects(skipMockingData: true)
        }
    }
}

// enum SharedRecipeLinkView {
//    private static func getTitleForegroundColor(for recipe: RecipeRecord) -> Color {
//        if recipe.isSoftDeleted() {
//            return .red
//        }
//
//        if recipe.syncToken?.isTokenOutOfDate() ?? true {
//            return .orange
//        }
//
//        return .green
//    }
//
//    @ViewBuilder
//    static func getTitleView(for recipe: RecipeRecord) -> some View {
//        HStack(alignment: .center) {
//            Group {
//                if false {
//                    SpinningSyncIcon()
//                } else if recipe.syncToken?.isTokenOutOfDate() ?? true {
//                    Image(systemName: "arrow.triangle.2.circlepath")
//                } else {
//                    Image(systemName: "checkmark")
//                }
//            }
//
//            Text(recipe.title ?? "")
//        }.foregroundColor(SharedRecipeLinkView.getTitleForegroundColor(for: recipe))
//    }
// }

struct RecipeLinkTitleView: View {
    @ObservedObject var recipe: RecipeRecord
    @EnvironmentObject var syncContext: SyncContextInfo

    var body: some View {
        HStack(alignment: .center) {
            Group {
                if syncContext.isSyncInProgress {
                    SpinningSyncIcon()
                } else if self.recipe.syncToken?.isTokenOutOfDate() ?? true {
                    Image(systemName: "arrow.triangle.2.circlepath")
                } else {
                    Image(systemName: "checkmark")
                }
            }

            Text(recipe.title ?? "")
        }.foregroundColor(self.getTitleForegroundColor())
    }

    private func getTitleForegroundColor() -> Color {
        if self.recipe.isSoftDeleted() {
            return .red
        }

        if self.recipe.syncToken?.isTokenOutOfDate() ?? true {
            return .orange
        }

        return .green
    }
}
