//
//  DetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import PhotosUI
import SwiftUI

struct DetailedImageView: View {
//    @Binding var selectedImage: UIImage?
//    @Binding var selectedImageAsset: PHAsset?

    @ObservedObject var viewData: SelectedImageData

    var body: some View {
        VStack {
            ZoomableScrollView {
                self.formattedImage()
            }.onAppear {
//                print("Image data: ")
//                print(self.selectedImage!)
//                print("------\n\n")

                let options = PHContentEditingInputRequestOptions()
                options.isNetworkAccessAllowed = true // download asset metadata from iCloud if needed

                self.viewData.imageAsset?.requestContentEditingInput(with: options) { (contentEditingInput: PHContentEditingInput?, _) in
                    let fullImage = CIImage(contentsOf: contentEditingInput!.fullSizeImageURL!)

                    if let fullImage {
                        print("Image data: ")
                        print(fullImage.properties)
                        print("------\n\n")
                    } else {
                        print("No full image data found")
                    }
                }
            }
        }
    }

    func formattedImage() -> some View {
        return Group {
            // Show the image if it exists (should almost always be the case)
            if let imgFound = self.viewData.image {
                Image(uiImage: imgFound)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }

            // Fallback to a random string message
            if self.viewData.image == nil {
                Text("Error! No image was selected. You likely need to debug why").foregroundColor(.red)
            }
        }
    }
}

struct DetailedImageView_Previews: PreviewProvider {
    static var previews: some View {
        DetailedImageView(viewData: SelectedImageData()) // selectedImage: .constant(nil), selectedImageAsset: .constant(nil)
    }
}
