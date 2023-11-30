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
    @State private var selectedImageStableId: String = ""

    var body: some View {
        Section("Images") {
            VStack {
                Text("total num: \(self.recipeReflection.assets.count)")
                ScrollView(.horizontal) {
                    HStack(spacing: 5) {
                        ForEach(self.recipeReflection.assets, id: \.stableId) { asset in

                            SmallImageView(asset: asset) {
                                self.openCarousel(toImage: asset.stableId)
                            }
                        }
                    }.id(self.recipeReflection.assets.count)
                }

                // Add the button responsible for changing the image
                Button("Add") {
                    self.isPhotoPickerPresented = true
                }.buttonStyle(.bordered)
            }
        }
        .sheet(isPresented: self.$imageCarouselPresented) {
            CarouselView(visibleAssetStableId: self.$selectedImageStableId)
        }
        .ignoresSafeArea(edges: [.leading, .trailing])
        .photosPicker(isPresented: self.$isPhotoPickerPresented, selection: self.$photoPickerItem, photoLibrary: .shared())
        .onChange(of: self.photoPickerItem) { pickedAssets in
            guard pickedAssets.count > 0 else { return }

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

            self.photoPickerItem = []
        }
    }

    private func openCarousel(toImage stableId: String) {
        self.selectedImageStableId = stableId
        self.imageCarouselPresented = true
    }
}

/// Only used in RecipeAssetEditView. Must be it's own view to make sure changes made to `asset` can be observed properly
struct SmallImageView: View {
    @ObservedObject public var asset: RecipeReflection.TnyByteAssetReflection

    var onImageClick: () -> Void
    let imageSize: CGFloat = 120

    var body: some View {
        // Show the image (if it exists)
        if !self.asset.isEmpty {
            Button(action: self.onImageClick) {
                if let uiImage = asset.imageData {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .clipped()
                        .frame(width: self.imageSize, height: self.imageSize, alignment: .center)

                } else {
                    Image(systemName: "photo")
                        .resizable()
                        .imageScale(.large)
                        .scaledToFit()
                        .padding()
                        .frame(width: self.imageSize, height: self.imageSize, alignment: .center)
                }
            }
        }
    }
}

struct CarouselView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject private var recipeReflection: RecipeReflection
    @Binding public var visibleAssetStableId: String
    @FocusState private var textFieldFocused: Bool

    var body: some View {
        NavigationStack {
            TabView(selection: self.$visibleAssetStableId) {
                ForEach(self.recipeReflection.assets, id: \.stableId) { asset in
                    CarouselImageView(asset: asset, textFieldFocused: self.$textFieldFocused)
                        .tag(asset.stableId)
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
            .onChange(of: self.visibleAssetStableId) { _ in
                withAnimation {
                    self.textFieldFocused = false
                }
            }
        }
    }

    @ViewBuilder
    public func dismissCarousel() -> some View {
        Button("Done") {
            self.dismiss()
        }
    }

    @ViewBuilder
    public func removeAssetButton() -> some View {
        Button {
            withAnimation {
                guard let indexToRemove = self.recipeReflection.assets.firstIndex(where: { $0.stableId == self.visibleAssetStableId }) else { return }
                self.recipeReflection.removeAsset(at: indexToRemove)

                // Get the next image we need to focus on, or just return
                var nextIndex = (indexToRemove + 1) % self.recipeReflection.assets.count
                while nextIndex != indexToRemove {
                    if !self.recipeReflection.assets[nextIndex].shouldDeleteOldAsset {
                        break
                    }

                    nextIndex = (nextIndex + 1) % self.recipeReflection.assets.count
                }

                // If we couldn't find a non-deleted asset, dismiss the sheet
                if nextIndex == indexToRemove {
                    self.dismiss()
                    return
                }

                self.visibleAssetStableId = self.recipeReflection.assets[nextIndex].stableId
            }
        } label: {
            Image(systemName: "trash")
            Text("Delete")
        }
    }
}

/// Only used in RecipeAssetEditView. Must be it's own view to make sure changes made to `asset` can be observed properly
struct CarouselImageView: View {
    @ObservedObject public var asset: RecipeReflection.TnyByteAssetReflection
    @FocusState.Binding public var textFieldFocused: Bool

    var body: some View {
        // Show the image (if it exists)
        if !self.asset.isEmpty {
            VStack {
                if let uiImage = self.asset.imageData {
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

                TextField("Caption", text: self.$asset.caption)
                    .textFieldStyle(.roundedBorder)
                    .focused(self.$textFieldFocused)
                    .padding([.leading, .trailing, .bottom], 10)
            }
            .padding([.bottom], 30)
        }
    }
}
