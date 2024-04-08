//
//  RecipeViewer.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

public struct LoadedImageAsset: Equatable, Hashable {
    public var assetRecord: AssetRecord
    public var imageData: UIImage
}

struct RecipeViewer: View {
    private let logger = LoggerFactory("RecipeViewer")

    @Environment(\.managedObjectContext) private var viewContext

    @ObservedObject var recipe: RecipeRecord

    @State var assetImages: [LoadedImageAsset] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                RecipeViewer.ImageSlider(loadedAssets: self.$assetImages)

                RecipeViewerTitle()
                RecipeViewer.SectionSpacer()

                RecipeViewer.IngredientsSection()
                RecipeViewer.SectionSpacer()

                let sectionArray = self.recipe.sections?.array as? [RecipeSection] ?? []

                ForEach(Array(zip(sectionArray, sectionArray.indices)), id: \.0) { section, index in
                    RecipeViewer.StepsSection(section: section, showDefaultTitle: index != 0)
                    RecipeViewer.SectionSpacer()
                }
            }
            .environmentObject(self.recipe)
            // Without saying that the scrollview should take the full width,
            // swiftUI will randomly decide to add extra padding
            .frame(
                minWidth: 0,
                maxWidth: .infinity,
                minHeight: 0,
                maxHeight: .infinity,
                alignment: .topLeading
            )
        }
        // Only ignore the top edge if there's an image to occupy it
        .ignoresSafeArea(edges: self.assetImages.isEmpty ? [] : [.top])
        .onAppear {
            self.loadAllImages()
        }
        .toolbar {
            ToolbarItem {
                NavigationLink(value: InSigFigNavDests.recipeEditor(recipe: self.recipe)) {
                    Text("Edit")
                }
            }
        }
    }

    func loadAllImages() {
        Task {
            let assetsToLoad = self.recipe.assets?.array as? [AssetRecord] ?? []

            // Load all the images attached to the recipe
            var tempAssetImages: [LoadedImageAsset] = []
            for singleAsset in assetsToLoad {
                guard let data = await PhotoUtils.loadImageData(assetRecord: singleAsset) else { continue }
                guard let image = UIImage(data: data) else { continue }
                tempAssetImages.append(LoadedImageAsset(assetRecord: singleAsset, imageData: image))
            }

            // Load the thumbnail and set it as the first image
            if let asset = recipe.thumbnail,
               let data = await PhotoUtils.loadImageData(assetRecord: asset),
               let thumbnailImage = UIImage(data: data)
            {
                tempAssetImages.insert(LoadedImageAsset(assetRecord: asset, imageData: thumbnailImage), at: 0)
            }

            await MainActor.run {
                self.assetImages = tempAssetImages
            }
        }
    }
}

extension RecipeViewer {
    static func SectionSpacer() -> some View {
        Spacer(minLength: 20)
    }

    static func SubHeading(_ text: String) -> Text {
        Text(text)
            .foregroundColor(.accentColor)
            .font(.title2)
    }
}

struct RecipeView_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeViewer(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
        }
//        return RecipeViewer(recipe: recipe, inEditMode: true)
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0 ..< Swift.min($0 + size, count)])
        }
    }
}
