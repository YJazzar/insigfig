//
//  DetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import PhotosUI
import PopupView
import SwiftUI

class SelectedImageData: ObservableObject {
    @Published var showExpandedImage: Bool = false
    @Published var imageAsset: PHAsset?
    @Published var image: UIImage?
    @Published var metadata: [String: Any]?
    @Published var imageURL: URL?

    func selectNewImage(withAsset newAsset: PHAsset) {
        self.imageAsset = newAsset

        // Load the actual image:
        PHImageManager
            .default()
            .requestImage(
                for: newAsset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFill,
                options: self.getImageLoadOptions(),
                resultHandler: self.onNewImageLoaded
            )
    }

    func onNewImageLoaded(_ img: UIImage?, _ m: [AnyHashable: Any]?) {
        self.image = img
        self.showExpandedImage = true
        self.getMetaDataAndUrl()
    }

    private func getImageLoadOptions() -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.isNetworkAccessAllowed = true
        requestOptions.deliveryMode = .opportunistic
        return requestOptions
    }

    private func getMetaDataAndUrl() {
        let options = PHContentEditingInputRequestOptions()
        options.isNetworkAccessAllowed = true // download asset metadata from iCloud if needed

        self.imageAsset?.requestContentEditingInput(with: options)
            { (contentEditingInput: PHContentEditingInput?, _) in

                if contentEditingInput?.mediaType == .image {
                    let fullImage = CIImage(contentsOf: contentEditingInput!.fullSizeImageURL!)
                    self.metadata = fullImage?.properties
                    self.imageURL = contentEditingInput!.fullSizeImageURL
//                } else if contentEditingInput?.mediaType == .video {
//                    self.loadVidoeInstead()
                }
                else {
                    self.image = nil
                    self.imageAsset = nil
                    self.metadata = nil
                    self.imageURL = nil
                }

//                if contentEditingInput?.mediaType == .video {
//                    Task {
//                        do {
//                            var finalMD: String = ""
//                            for format in try await contentEditingInput!.audiovisualAsset!.load(.availableMetadataFormats) {
//                                finalMD = finalMD + "\n---\n" + String(describing: try await contentEditingInput!.audiovisualAsset!.loadMetadata(for: format))
//                                // Process the format-specific metadata collection.
//                            }
//                            self.metadata = ["video_md": finalMD]
//                        } catch {
//                            print("Error: \(error)")
//                        }
//                    }
//                    return
//                }
            }
    }

    private func loadVidoeInstead() {}
}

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

            // We could be loading
            else if self.viewData.imageAsset != nil {
                ProgressView()
            }

            // We probably just don't have an image selected
            else {
                Image(systemName: "questionmark.folder.fill")
//                    .resizable()
//                    .aspectRatio(contentMode: .fit)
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
