//
//  RecipeAssetEditView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import PhotosUI
import SwiftUI

struct RecipeAssetEditView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var recipeReflection: RecipeReflection
    @EnvironmentObject private var inSigOverlays: InSigOverlays

    @State private var photoPickerItem: [PhotosPickerItem] = []
    @State private var isPhotoPickerPresented: Bool = false
    @State private var imageCarouselPresented: Bool = false
    @State private var selectedImageIndex: Int = 0

    var body: some View {
        let zippedArr = Array(zip(self.recipeReflection.assets.indices, self.recipeReflection.assets))

        Section("Images") {
            VStack {
                ScrollView(.horizontal) {
                    HStack(spacing: 5) {
                        ForEach(zippedArr, id: \.1.stableId) { index, asset in
                            self.renderAsset(index, asset)
                        }
                    }
                }

                // Add the button responsible for changing the image
                Button("Add") {
                    self.isPhotoPickerPresented = true
                }.buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: self.$imageCarouselPresented) {
            ImageCarousel(visibleAssetIndex: self.$selectedImageIndex)
        }
        .ignoresSafeArea(edges: [.leading, .trailing])
        .photosPicker(isPresented: self.$isPhotoPickerPresented, selection: self.$photoPickerItem, photoLibrary: .shared())
        .onChange(of: self.photoPickerItem) { pickedAssets in
            // Based on the PhotosPickerItem object, fetch the PHAsset for it
            var fetchedAssets: [PHAsset] = []

            pickedAssets.forEach { newAsset in
                if let localID = newAsset.itemIdentifier {
                    let result = PHAsset.fetchAssets(withLocalIdentifiers: [localID], options: nil)

                    // If the image wasn't fetched, display an error and return
                    guard let actualAsset = result.firstObject else {
                        Task {
                            _ = await self.inSigOverlays.showAlert(using: InSigAlerts.CouldNotLoadImageAlert())
                        }
                        return
                    }
                    fetchedAssets.append(actualAsset)
                }
            }

            // Create the asset and add it the the list
            self.recipeReflection.addAssets(using: fetchedAssets)
        }
    }

    @ViewBuilder
    public func renderAsset(_ index: Int, _ asset: RecipeReflection.TnyByteAssetReflection) -> some View {
        let imageSize: CGFloat = 120

        // Show the image (if it exists)
        Button(action: { self.openCarousel(toImage: index) }) {
            if let uiImage = asset.imageData {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .clipped()
                    .frame(width: imageSize, height: imageSize, alignment: .center)

            } else {
                Image(systemName: "photo")
                    .resizable()
                    .imageScale(.large)
                    .scaledToFit()
                    .padding()
                    .frame(width: imageSize, height: imageSize, alignment: .center)
            }
        }
    }

    private func openCarousel(toImage index: Int) {
        self.selectedImageIndex = index
        self.imageCarouselPresented = true
    }
}

struct ImageCarousel: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject private var recipeReflection: RecipeReflection
    @Binding public var visibleAssetIndex: Int
    @FocusState private var textFieldFocused: Bool

    var body: some View {
        let zippedArr = Array(zip(self.recipeReflection.assets.indices, self.$recipeReflection.assets))
        NavigationStack {
            TabView(selection: self.$visibleAssetIndex) {
                ForEach(zippedArr, id: \.0) { index, asset in
                    self.renderAsset(asset)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    self.dismissCarousel()
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    self.removeAssetButton()
                }
            }
            .onChange(of: self.visibleAssetIndex) { _ in
                withAnimation {
                    self.textFieldFocused = false
                }
            }
        }
    }

    @ViewBuilder
    public func removeAssetButton() -> some View {
        Button("Done") {
            self.dismiss()
        }
    }

    @ViewBuilder
    public func dismissCarousel() -> some View {
        Button {
            withAnimation {
                self.recipeReflection.removeAsset(at: self.visibleAssetIndex)
                if self.recipeReflection.assets.isEmpty {
                    self.dismiss()
                }
            }
        } label: {
            Image(systemName: "trash")
            Text("Delete")
        }
    }

    @ViewBuilder
    public func renderAsset(_ asset: Binding<RecipeReflection.TnyByteAssetReflection>) -> some View {
        // Show the image (if it exists)
        VStack {
            if let uiImage = asset.imageData.wrappedValue {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()

            } else {
                Image(systemName: "photo")
                    .resizable()
                    .imageScale(.large)
                    .scaledToFit()
                    .padding()
            }

            TextField("Caption", text: asset.caption)
                .textFieldStyle(.roundedBorder)
                .focused(self.$textFieldFocused)
                .padding([.leading, .trailing, .bottom], 10)
        }
        .padding([.bottom], 30)
    }
}
