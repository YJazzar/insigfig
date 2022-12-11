//
//  GalleryView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/7/22.
//

import PhotosUI
import SwiftUI

class SelectedImageData: ObservableObject {
    @Published var showExpandedImage: Bool = false
    @Published var imageAsset: PHAsset?
    @Published var image: UIImage?
    @Published var metadata: [String: Any]?
    @Published var imageURL: URL?

    func selectNewImage(withAsset newAsset: PHAsset) {
        self.imageAsset = newAsset

        print("test print-4: ", newAsset.hashValue)
        print("test print-3: ", newAsset.mediaSubtypes)
        print("test print-2: ", newAsset.location)
        print("test print-1: ", newAsset.creationDate)
        print("test print0: ", newAsset.adjustmentFormatIdentifier)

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

    func onNewImageLoaded(_ img: UIImage?, _ _: [AnyHashable: Any]?) {
        self.image = img
        self.showExpandedImage = img != nil
        self.getMetaData()

        print("test print1: ", img?.accessibilityIdentifier)
        print("test print2: ", img?.imageAsset.hashValue)
        print("test print3: ", img?.hashValue)
        print("test print4: ", img?.configuration?.description)
    }

    private func getImageLoadOptions() -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.deliveryMode = .opportunistic
        return requestOptions
    }

    private func getMetaData() {
        let options = PHContentEditingInputRequestOptions()
        options.isNetworkAccessAllowed = true // download asset metadata from iCloud if needed

        self.imageAsset?.requestContentEditingInput(with: options)
            { (contentEditingInput: PHContentEditingInput?, _) in
                if contentEditingInput?.mediaType == .video {
                    Task {
                        do {
                            var finalMD: String = ""
                            for format in try await contentEditingInput!.audiovisualAsset!.load(.availableMetadataFormats) {
                                finalMD = finalMD + "\n---\n" + String(describing: try await contentEditingInput!.audiovisualAsset!.loadMetadata(for: format))
                                // Process the format-specific metadata collection.
                            }
                            self.metadata = ["video_md": finalMD]
                        } catch {
                            print("Error: \(error)")
                        }
                    }
                    return
                }
                self.imageURL = contentEditingInput!.fullSizeImageURL
                print("URL: ", self.imageURL)
                let fullImage = CIImage(contentsOf: contentEditingInput!.fullSizeImageURL!)
                self.metadata = fullImage?.properties
            }
    }
}

struct GalleryView: View {
    @State var photoAuthorizationStatus: PHAuthorizationStatus?
    @StateObject var viewData: SelectedImageData = .init()
    @State var photoFetchResults: PHFetchResult<PHAsset>?

    var body: some View {
        NavigationView {
            VStack {
                if self.photoAuthorizationStatus == .authorized {
                    if self.photoFetchResults == nil {
                        ProgressView()
                    }

                    if self.photoFetchResults != nil {
                        GalleryViewControllerRepresentable(
                            viewData: self.viewData,
                            photoFetchResults: self.photoFetchResults
                        )
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                        .edgesIgnoringSafeArea(.all)
                    }
                }

                if self.photoAuthorizationStatus == .notDetermined {
                    ProgressView()
                }

                if self.photoAuthorizationStatus != .authorized && self.photoAuthorizationStatus != .notDetermined {
                    Text("Check your settings and make sure the app has access to all your photos")
                        .padding(10)
                }

                // Show the selected image if it exists
                NavigationLink(
                    destination: DetailedImageView(viewData: self.viewData),
                    isActive: self.$viewData.showExpandedImage
                ) {
                    EmptyView()
                }
            }
        }.onAppear(perform: self.onGalleryViewAppear)
    }

    func onGalleryViewAppear() {
        TaskHelper.background(background: self.checkPhotoAuthorization)
    }
}

/** Helper functions that can handle requesting user permissions to access device Photos */
extension GalleryView {
    /** Checks if the app already has authorization to access user's photos */
    func checkPhotoAuthorization() {
        let status = PHPhotoLibrary.authorizationStatus()
        print("Checked Photo Library authorization and found: \(status)")

        if status == .notDetermined {
            self.requestPhotoAuthorization()
        } else {
            self.setPhotoAuthorizationStatus(status)
        }
    }

    /** Shows the popup to request authorization */
    func requestPhotoAuthorization() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite, handler: { status in
            // Set the new status. Make sure .notDetermined isn't set from here (probably not possible for it to come back as .notDetermined if we're requesting permission from the user directly)
            self.setPhotoAuthorizationStatus(status == .notDetermined ? .denied : status)
        })
    }

    /** Sets the new authorization status (assumes the caller is running in a background thread, and dispatches the update to the main thread) */
    func setPhotoAuthorizationStatus(_ newStatus: PHAuthorizationStatus) {
        if newStatus == .authorized {
            self.fetchPhotos()
        }

        DispatchQueue.main.asyncAfter(deadline: .now()) {
            self.photoAuthorizationStatus = newStatus
        }
    }

    /** Once we confirmed that we have permission to read user Photos, we'll fetch all the image assets on the device */
    func fetchPhotos() {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.predicate = NSPredicate(format: "mediaType = %d || mediaType = %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        self.photoFetchResults = PHAsset.fetchAssets(with: fetchOptions)
    }
}

struct GalleryView_Previews: PreviewProvider {
    static var previews: some View {
        GalleryView()
    }
}
