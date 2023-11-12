//
//  RecipeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

struct LoadedImageAsset {
    public var tnyByteAsset: TnyByteAsset
    public var imageData: UIImage
}

struct RecipeView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @ObservedObject var recipe: RecipeRecord
    private let logger = LoggerFactory("RecipeView")
    @State var assetImages: [LoadedImageAsset] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                self.recipeHeaderInfo()
                self.sectionSpacer()

                self.ingredientsSection()
                let sectionArray = self.recipe.sections?.array as? [RecipeSection] ?? []

                ForEach(Array(zip(sectionArray, sectionArray.indices)), id: \.0) { section, index in
                    self.stepsSection(section: section, repressTitleIfNil: index != 0)
                }
            }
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
        // Load all the images attached to the recipe
        assetImages = (recipe.assets?.array as? [TnyByteAsset] ?? []).compactMap { asset in
            guard let data = TnyByteAsset.getAssetData(asset: asset) else { return nil }
            guard let image = UIImage(data: data) else { return nil }
            return LoadedImageAsset(tnyByteAsset: asset, imageData: image)
        }

        // Load the thumbnail and set it as the first image
        guard let asset = recipe.thumbnail else { return }
        guard let data = TnyByteAsset.getAssetData(asset: asset) else { return }
        guard let thumbnailImage = UIImage(data: data) else { return }
        assetImages.insert(LoadedImageAsset(tnyByteAsset: asset, imageData: thumbnailImage), at: 0)
    }

    @ViewBuilder
    func recipeHeaderInfo() -> some View {
        if !assetImages.isEmpty {
            TabView {
                ForEach(self.assetImages, id: \.tnyByteAsset) { image in
                    ZStack {
                        Image(uiImage: image.imageData)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 450)

                        VStack {
                            Spacer()
                            self.imageCaptionOverlay(image)
                        }
                        .padding([.bottom], 35)
                    }
                }
            }
            .frame(height: 450)
            .tabViewStyle(PageTabViewStyle())
        }

        Text(recipe.title ?? "-")
            .font(.title)
            .foregroundColor(.accentColor)

        Text(recipe.category?.name ?? "-")
            .font(.caption)
            .foregroundColor(.secondary)
    }

    @ViewBuilder
    func imageCaptionOverlay(_ asset: LoadedImageAsset) -> some View {
        if let caption = asset.tnyByteAsset.caption, !caption.isEmpty {
            ZStack {
                Text(caption)
                    .font(.callout)
                    .padding(6)
                    .foregroundColor(.white)
            }.background(Color.black)
                .opacity(0.8)
                .cornerRadius(10.0)
                .padding(6)
        }
    }

    @ViewBuilder
    func ingredientsSection() -> some View {
        subHeading("Ingredients")

        if let ingredients = recipe.ingredients?.array as? [Ingredient] {
            ForEach(ingredients, id: \.self) { ingredient in
                Text("\(ingredient.amount ?? "-"): \(ingredient.category?.name ?? "-")")
            }
            .padding([.leading], 15)
        } else {
            Text("No ingredients")
                .foregroundColor(.red)
        }
        sectionSpacer()
    }

    @ViewBuilder
    func stepsSection(section: RecipeSection, repressTitleIfNil: Bool) -> some View {
        if let title = section.title {
            subHeading(title)
        } else if !repressTitleIfNil {
            subHeading("Instructions")
        }

        let steps = section.steps?.array as? [RecipeStep] ?? []

        ForEach(Array(steps.enumerated()), id: \.element.self) { index, step in
            VStack {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(index + 1): ")
                        .foregroundColor(.secondary)
                    Text("\(step.instruction ?? "")")
                }
            }
        }.padding([.leading], 15)

        sectionSpacer()
    }

    func sectionSpacer() -> some View {
        Spacer(minLength: 20)
    }

    func subHeading(_ text: String) -> Text {
        Text(text)
            .foregroundColor(.accentColor)
            .font(.title2)
    }
}

// struct ToggleableLine: View {
//    @State private var isOn: Bool = false
//    public var text: String
//
//    @ViewBuilder
//    var body: some View {
//        Toggle(text, isOn: self.$isOn)
//            .toggleStyle(.checkbox)
//    }
// }

struct RecipeView_Previews: PreviewProvider {
    static var previews: some View {
        PersistenceController.mockPreviewData()
        let vc = PersistenceController.getViewContext()
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeView(recipe: recipe)
                .addMockEnvObjects(skipMockingData: true)
        }
//        return RecipeView(recipe: recipe, inEditMode: true)
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0 ..< Swift.min($0 + size, count)])
        }
    }
}
