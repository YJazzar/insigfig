//
//  DetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import PhotosUI
import PopupView
import SwiftUI

struct DetailedImageView: View {
    @State var isMetaDataShowing: Bool = false
    @ObservedObject var viewData: SelectedImageData

    var body: some View {
        VStack {
            ZoomableScrollView {
                self.FormattedImage()
            }
            self.ImageToolbar()
        }

        .onSwipeGesture(handler: self.onSwipeGesture)
        .sheet(isPresented: self.$isMetaDataShowing) {
            self.MetaDataSheetView()
        }
    }

    func ImageToolbar() -> some View {
        return HStack {
            Button("Test Backup", action: self.testUpload).foregroundColor(.green)
        }
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 0))
    }

    /** Contents of the sheet when a swipeUp gesture is detected */
    func MetaDataSheetView() -> some View {
        NavigationView {
            VStack {
                ScrollView {
                    Text(String(describing: self.viewData.metadata))
                }
                .padding(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10)) // pad the sides
            }
            .navigationTitle("Photo metadata")
            .navigationBarTitleDisplayMode(.inline)
            .background(Color(UIColor.systemBackground))
        }
    }

    /** Returns a view of the image component */
    func FormattedImage() -> some View {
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

    /** Creates a DragGesture object that will be registered with the image */
    func onSwipeGesture(_ type: SwipeType) {
        print("Gesture detected: \(type.rawValue)")
        if type == .upSwipe {
            self.isMetaDataShowing = true
        }
    }

    func testUpload() {
        print("Testing upload")
        TaskHelper.background(background: {
            Task {
                await PhotoActions.sendImage(
                    asset: self.viewData.imageAsset!,
                    image: self.viewData.image!,
                    metaData: self.viewData.metadata!,
                    imageUrl: self.viewData.imageURL
                )
            }
        })
    }
}

struct DetailedImageView_Previews: PreviewProvider {
    static var previews: some View {
        DetailedImageView(viewData: SelectedImageData())
    }
}
