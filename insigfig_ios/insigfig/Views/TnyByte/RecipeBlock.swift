//
//  RecipeBlock.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/5/23.
//

import SwiftUI

struct RecipeBlock: View {
    @ObservedObject public var recipe: RecipeRecord
    @State private var recipeThumbnailData: UIImage? = nil

    var body: some View {
        NavigationLink {
            RecipeView(recipe: self.recipe)
        } label: {
            ZStack(alignment: .bottom) {
                // Figure out what style of block this is
                if let image = self.recipeThumbnailData {
                    self.RecipeBlockWithImage(image: image)
                } else {
                    self.RecipeBlockWithNoImage()
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 100)
            .padding(.all, 10)
        }
        .onAppear { self.recipeWasChanged(to: self.recipe) }
        .onChange(of: self.recipe) { newRecipe in
            self.recipeWasChanged(to: newRecipe)
        }
    }

    @ViewBuilder
    private func RecipeBlockWithImage(image: UIImage) -> some View {
        Group {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity) // Fill as much space as the image can
                .clipped()
                .cornerRadius(10)
                .shadow(color: Color.primary.opacity(0.3), radius: 1)
            
            Text(self.recipe.title ?? "-")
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

    @ViewBuilder
    private func RecipeBlockWithNoImage() -> some View {
        Text(self.recipe.title ?? "-")
    }

    func recipeWasChanged(to recipe: RecipeRecord) {
        // Get the image data first
        if let asset = recipe.thumbnail, let data = TnyByteAsset.getAssetData(asset: asset) {
            self.recipeThumbnailData = UIImage(data: data)
        }
    }
}

struct RecipeBlock_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeBlock(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
        }
    }
}
