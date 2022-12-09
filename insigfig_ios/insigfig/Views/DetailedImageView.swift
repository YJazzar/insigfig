//
//  DetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import SwiftUI

struct DetailedImageView: View {
    @Binding var selectedImage: UIImage?

    var body: some View {
        VStack {
            Text("Inside navigation view")
            self.formattedImage()
        }
    }

    func formattedImage() -> some View {
        // Figure out the size to be used when scaling the image
        let maxWidth = UIScreen.main.bounds.size.width
        let maxHeight = UIScreen.main.bounds.size.height - 100
        let scaledSize = CGSize(width: maxWidth, height: maxHeight)
        let scaledImage = self.selectedImage?.scale(scaledSize, .aspectFit)

        return Group {
            // Show the image if it exists (should almost always be the case
            if let scaledImage {
                Image(uiImage: scaledImage)
            }

            // Fallback to a random string message
            if scaledImage == nil {
                Text("Error! No image was selected. You likely need to debug why").foregroundColor(.red)
            }
        }
    }
}

struct DetailedImageView_Previews: PreviewProvider {
    static var previews: some View {
        DetailedImageView(selectedImage: .constant(nil))
    }
}
