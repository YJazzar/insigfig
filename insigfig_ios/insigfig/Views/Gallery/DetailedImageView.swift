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

        // Reset all other variables
        self.image = nil
        self.metadata = nil
        self.imageURL = nil

        // Fetch metadata and URL
        if newAsset.mediaType == .image {
            self.loadImage()
        } else if newAsset.mediaType == .video {
            self.loadVideo()
        } else {
            print("Error! Could not load the asset. Most likely it's an unknown type. Debug for more")
        }
    }

    func onNewImageLoaded(_ image: UIImage?, _ metadata: [AnyHashable: Any]?) {
        self.image = image
        self.showExpandedImage = true
        self.loadMetadata()
    }

    private func getImageLoadOptions() -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.isNetworkAccessAllowed = true
        requestOptions.deliveryMode = .opportunistic
        return requestOptions
    }

    /** Once we have a new asset, loads whatever metadata we can find, and tries to locate the resource URL and the actual image */
    private func loadImage() {
        // Load the actual image. Note, this will run asynchronously
        PHImageManager
            .default()
            .requestImage(
                for: self.imageAsset!,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFill,
                options: self.getImageLoadOptions(),
                resultHandler: self.onNewImageLoaded
            )
    }

    /** If the current PHAsset is a video, load the URL associated with the video + metadata  */
    private func loadVideo() {
        // Load the video
        let options = PHVideoRequestOptions()
        options.version = .original
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        PHImageManager
            .default()
            .requestAVAsset(
                forVideo: self.imageAsset!,
                options: options,
                resultHandler: { (asset: AVAsset?, _: AVAudioMix?, _: [AnyHashable: Any]?) in
                    Task { @MainActor in
                        if let urlAsset = asset as? AVURLAsset {
                            let localVideoUrl: URL = urlAsset.url as URL
                            self.imageURL = localVideoUrl
                            self.loadMetadata()
                            self.showExpandedImage = true
                        } else {
                            self.imageURL = nil
                        }
                    }
                }
            )
    }

    private func loadMetadata() {
        // Load metadata
        let options = PHContentEditingInputRequestOptions()
        options.isNetworkAccessAllowed = true
        self.imageAsset?.requestContentEditingInput(with: options) { (contentEditingInput: PHContentEditingInput?, _) in

            if contentEditingInput?.mediaType == .image {
                let fullImage = CIImage(contentsOf: contentEditingInput!.fullSizeImageURL!)
                self.metadata = fullImage?.properties
                self.imageURL = contentEditingInput!.fullSizeImageURL
            } else {
                self.loadVideoMetadata(contentEditingInput)
            }
        }
    }

    private func loadVideoMetadata(_ contentEditingInput: PHContentEditingInput?) {
        // Load metadata
        Task {
            do {
                var videoMetadata: [String: Any] = [:]
                var index = 0
                for format in try await contentEditingInput!.audiovisualAsset!.load(.availableMetadataFormats) {
                    videoMetadata[String(describing: index)] = String(describing: try await contentEditingInput!.audiovisualAsset!.loadMetadata(for: format))
                    index += 1
                }

                Task { @MainActor [videoMetadata] in
                    self.metadata = videoMetadata
                }
            } catch {
                print("Error occurred while retrieving video metadata and URL: \(error)")
            }
        }
    }
}

struct DetailedImageView: View {
    @EnvironmentObject var server: ServerConnection
    @State var isMetaDataShowing: Bool = false
    @ObservedObject var viewData: SelectedImageData

    var body: some View {
        VStack {
            ZoomableScrollView {
                self.formattedImage()
            }
            self.imageToolbar()
        }

        .onSwipeGesture(handler: self.onSwipeGesture)
        .sheet(isPresented: self.$isMetaDataShowing) {
            self.metaDataSheetView()
        }
    }

    func imageToolbar() -> some View {
        return HStack {
            Button("Test Backup", action: self.testUpload).foregroundColor(.green)
        }
        .padding(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 0))
    }

    /** Contents of the sheet when a swipeUp gesture is detected */
    func metaDataSheetView() -> some View {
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
    func formattedImage() -> some View {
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
//            Task {
//                await self.server.sendImage(
//                    asset: self.viewData.imageAsset!,
//                    metaData: self.viewData.metadata!,
//                    imageUrl: self.viewData.imageURL
//                )
//            }

            Task {
//                await self.server.sendImageMultipart(
//                    asset: self.viewData.imageAsset!,
//                    metaData: self.viewData.metadata!,
//                    imageUrl: self.viewData.imageURL
//                )
            }
        })
    }
}

struct DetailedImageView_Previews: PreviewProvider {
    static var previews: some View {
        DetailedImageView(viewData: SelectedImageData())
    }
}
