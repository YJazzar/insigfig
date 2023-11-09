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

    var body: some View {
        ForEach(self.recipeReflection.assets, id: \.stableId) { asset in
            // Show the image (if it exists)
            if let uiImage = asset.imageData {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .clipped()
                    .frame(width: 110, height: 110, alignment: .center)
//                    .padding(5)
            } else {
                Image(systemName: "photo")
                    .resizable()
                    .imageScale(.large)
                    .scaledToFit()
                    .padding()
                    .frame(width: 110, height: 110, alignment: .center)
//                    .padding(5)
            }
        }

        // Add the button responsible for changing the image
        Button("Add media") {
            self.isPhotoPickerPresented = true
        }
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
            self.recipeReflection.setAssets(using: fetchedAssets)
        }
    }
}
