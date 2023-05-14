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

    var body: some View {
        NavigationLink(value: TnyByteNavDests.recipeViewer(recipe: self.recipe)) {
            self.RecipeBlockWithImage()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100)
        }
        .contextMenu { RecipeContextMenu(recipe: self.recipe) }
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

            Text(self.recipe.title ?? "")
                .foregroundColor(self.recipe.isSoftDeleted() ? .red : .white)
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
        do {
            if let asset = recipe.thumbnail, let data = TnyByteAsset.getAssetData(asset: asset) {
                print(data)
                print(asset)
                self.recipeThumbnailData = UIImage(data: data)
            }
        } catch {
            print("ERRORRRRR: \n\(String(describing: error))")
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
            RecipeImageLinkView(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
        }
    }
}
