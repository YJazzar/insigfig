//
//  RecipeBlock.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/5/23.
//

import SwiftUI

struct RecipeImageLinkView: View {
    @ObservedObject public var recipe: RecipeRecord
    @State private var recipeThumbnailData: UIImage?
    public var onShouldRefresh: () -> Void

    var body: some View {
        NavigationLink(value: InSigFigNavDests.recipeViewer(recipe: self.recipe)) {
            self.recipeBlockWithImage()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100)
                .contextMenu { RecipeContextMenu(recipe: self.recipe, onShouldRefresh: self.onShouldRefresh) }
        }
        .onAppear { self.recipeWasChanged(to: self.recipe) }
        .onChange(of: self.recipe) { newRecipe in
            self.recipeWasChanged(to: newRecipe)
        }
    }

    @ViewBuilder
    private func recipeBlockWithImage() -> some View {
        ZStack(alignment: .bottom) {
            self.thumbnailImage()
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
    private func thumbnailImage() -> some View {
        if let image = self.recipeThumbnailData {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ProgressView()
        }
    }

    func recipeWasChanged(to recipe: RecipeRecord) {
        // Get the image data first
        guard let asset = recipe.thumbnail,
              let codedAsset = CR_AssetRecord.toCodable(fromRecord: asset)
        else {
            return
        }

        Task {
            if let data = await PhotoUtils.loadImageData(codedAsset: codedAsset) {
                print(data)
                print(asset)

//                await MainActor.run {
                self.recipeThumbnailData = UIImage(data: data)
//                }
            }
        }
    }
}

struct RecipeImageLinkView_Previews: PreviewProvider {
    static var previews: some View {
        let vc = InSigfigPersistenceController.mockPreviewData().viewContext
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)
        try? vc.save()

        return NavigationView {
            RecipeImageLinkView(recipe: recipe, onShouldRefresh: {})
                .addMockEnvObjects()
        }
    }
}

struct RecipeLinkTitleView: View {
    @ObservedObject var recipe: RecipeRecord
    @EnvironmentObject var inSigSession: InSigSession

    var body: some View {
        HStack(alignment: .center) {
            if let syncToken = self.recipe.syncToken {
                SyncTokenStatusIcon(syncToken: syncToken)
            }
            Text(self.recipe.title ?? "")
        }.foregroundColor(SyncTokenStatusIcon.getSyncColor(syncToken: self.recipe.syncToken))
    }
}

struct SyncTokenStatusIcon: View {
    @ObservedObject var syncToken: SyncToken

    var body: some View {
        Group {
            if self.syncToken.isTokenOutOfDate() {
                SpinningSyncIcon(isRotating: self.syncToken.syncStatus == .isSyncing)
            } else {
                Image(systemName: "checkmark")
            }
        }.foregroundColor(SyncTokenStatusIcon.getSyncColor(syncToken: self.syncToken))
    }

    public static func getSyncColor(syncToken: SyncToken?) -> Color {
        guard let syncToken else { return .orange }

        if syncToken.isSoftDeleted {
            return .red
        }

        if syncToken.isTokenOutOfDate() {
            return .orange
        }

        return .green
    }
}
