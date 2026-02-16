//
//  RecipeHeaderField.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import Foundation
import PhotosUI
import SwiftUI

struct RecipeHeaderField: View {
    @EnvironmentObject private var inSigOverlays: InSigOverlays
    @EnvironmentObject private var recipeReflection: RecipeReflection
    @EnvironmentObject private var validationErrors: RecipeValidationError

    // State related to photo picker things
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showThumbnailActionSelection: Bool = false
    @State private var isPhotoPickerPresented: Bool = false

    var body: some View {
        // Hack warning: I'm putting the stuff in the header to escape the ugly form styling
        Section {} header: {
            HStack(alignment: .center) {
                self.thumbnailButton()

                VStack(alignment: .leading) {
                    // Recipe title/name entry field and validation errors
                    Group {
                        ExpandableTextEditor(content: self.$recipeReflection.title, placeholder: "Recipe Name")
                            .font(.title2)

                        let nameErrors: String = self.validationErrors.titleError.joined(separator: ", ")
                        if nameErrors != "" {
                            Text(nameErrors)
                                .foregroundColor(.red)
                        }
                    }

                    // Recipe category entry field and validation errors
                    Group {
                        CategorySelector(
                            categoryDesc: .TB_RecipeCategory,
                            categoryInput: self.$recipeReflection.category,
                            ghostText: "Category",
                            searchSheetTitle: "Recipe Category"
                        ).textFieldStyle(.roundedBorder)
                        let categoryErrors: String = self.validationErrors.categoryError.joined(separator: ", ")
                        Text(categoryErrors).foregroundColor(.red)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .listRowInsets(EdgeInsets())
            .textCase(nil)
        }
    }

    @ViewBuilder
    func thumbnailButton() -> some View {
        // Add the button responsible for changing the image
        Button(action: {
            // If there is no image, then let users pick immediately
            if self.recipeReflection.thumbnail.fileName == nil, self.recipeReflection.thumbnail.imageData == nil {
                self.isPhotoPickerPresented = true
                return
            }
            // Otherwise ask them what to do
            self.showThumbnailActionSelection = true
        }, label: {
            RecipeThumbnailImageView(thumbnailReflection: self.recipeReflection.thumbnail)
        })
        .photosPicker(
            isPresented: self.$isPhotoPickerPresented,
            selection: self.$photoPickerItem,
            matching: .images, photoLibrary: .shared()
        )
        .confirmationDialog(
            "Choose what to do",
            isPresented: self.$showThumbnailActionSelection
        ) {
            Button("Choose new image") {
                self.isPhotoPickerPresented = true
            }

            Button("Remove image", role: .destructive) {
                self.recipeReflection.thumbnail.removeImage()
            }

        }.textCase(nil)
        .onChange(of: self.photoPickerItem) { newItem in
            // Based on the PhotosPickerItem object, fetch the PHAsset for it
            var fetchedAsset: PHAsset?
            if let newItem, let localID = newItem.itemIdentifier {
                let result = PHAsset.fetchAssets(withLocalIdentifiers: [localID], options: nil)
                fetchedAsset = result.firstObject
            }

            // If the image wasn't fetched, display an error and return
            guard let fetchedAsset else {
                Task {
                    _ = await self.inSigOverlays.showAlert(using: InSigAlerts.CouldNotLoadImageAlert())
                }
                return
            }
            self.recipeReflection.thumbnail.setImage(withAsset: fetchedAsset)
        }
        .onChange(of: self.recipeReflection.thumbnail.imageData) { _ in
            print("image data changeddddd shoudl rerender....")
        }
    }
}

private struct RecipeThumbnailImageView: View {
    @ObservedObject public var thumbnailReflection: RecipeReflection.AssetRecordReflection

    var body: some View {
        // Show the image (if it exists)
        if let uiImage = self.thumbnailReflection.imageData {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .clipped()
                .frame(width: 110, height: 110, alignment: .center)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.gray, lineWidth: 1))
                .padding(5)
        } else {
            Image(systemName: "photo")
                .resizable()
                .imageScale(.large)
                .scaledToFit()
                .padding()
                .frame(width: 110, height: 110, alignment: .center)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.gray, lineWidth: 3))
                .padding(5)
        }
    }
}
