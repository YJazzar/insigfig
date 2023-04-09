//
//  RecipeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/14/23.
//

import CoreData
import SwiftUI

struct RecipeView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @ObservedObject var recipe: RecipeRecord
    private let logger = LoggerFactory("RecipeView")
    @State var thumbnailImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                self.RecipeHeaderInfo()
                self.SectionSpacer()

                self.IngredientsSection()
                let sectionArray = self.recipe.sections?.array as? [RecipeSection] ?? []

                ForEach(Array(zip(sectionArray, sectionArray.indices)), id: \.0) { section, index in
                    self.StepsSection(section: section, repressTitleIfNil: index != 0)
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
        .ignoresSafeArea(edges: self.thumbnailImage != nil ? [.top] : [])
        .onAppear {
            self.loadThumbnail()
        }
        .toolbar {
            ToolbarItem {
                Button("Send test") {
                    Task {
                        try await TnyByteServerActions.sendRecipe(recipe: self.recipe)
                    }
                }
            }

            ToolbarItem {
                NavigationLink {
                    RecipeEditor(recipe: self.recipe)
                } label: {
                    Text("Edit")
                }
            }
        }
    }

    func loadThumbnail() {
        if let asset = recipe.thumbnail,
           let data = TnyByteAsset.getAssetData(asset: asset)
        {
            thumbnailImage = UIImage(data: data)
        } else {
            thumbnailImage = nil
        }
    }

    @ViewBuilder
    func RecipeHeaderInfo() -> some View {
        if let image = thumbnailImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
        Text(recipe.title ?? "-")
            .font(.title)
            .foregroundColor(.accentColor)

        Text(recipe.category?.name ?? "-")
            .font(.caption)
            .foregroundColor(.secondary)
    }

    @ViewBuilder
    func IngredientsSection() -> some View {
        SubHeading("Ingredients")

        if let ingredients = recipe.ingredients?.array as? [Ingredient] {
            ForEach(ingredients, id: \.self) { ingredient in
                Text("\(ingredient.amount ?? "-"): \(ingredient.category?.name ?? "-")")
            }
            .padding([.leading], 15)
        } else {
            Text("No ingredients")
                .foregroundColor(.red)
        }
        SectionSpacer()
    }

    @ViewBuilder
    func StepsSection(section: RecipeSection, repressTitleIfNil: Bool) -> some View {
        if let title = section.title {
            SubHeading(title)
        } else if !repressTitleIfNil {
            SubHeading("Instructions")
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

        SectionSpacer()
    }

    func SectionSpacer() -> some View {
        Spacer(minLength: 20)
    }

    func SubHeading(_ text: String) -> Text {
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
        let vc = PersistenceController.preview.container.viewContext
        let recipe = TnyByteMocks.generateRandomRecipe(context: vc)

        do {
            try vc.save()
        } catch {}

        return NavigationView {
            RecipeView(recipe: recipe)
        }
//        return RecipeView(recipe: recipe, inEditMode: true)
    }
}
