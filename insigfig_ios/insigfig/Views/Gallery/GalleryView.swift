//
//  GalleryView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/7/22.
//

import PhotosUI
import SwiftUI

struct GalleryView: View {
    @EnvironmentObject var inSigSession: InSigSession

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
                        .edgesIgnoringSafeArea([.horizontal, .bottom])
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
            // .task {
            //     await self.inSigSession.photosBatcher.startBatching()
            // }
            .toolbar {
                ToolbarItem {
                    Button {
                        Task {
                            //                            let _ = await self.inSigSession.syncEngine.quickSync(.photos)
                            await self.inSigSession.photosBatcher.startBatching()
                        }
                    } label: {
                        Label("Sync", systemImage: "arrow.2.circlepath")
                    }
                }
                ToolbarItem {
                    Button {
                        Task {
//                            let _ = await self.inSigSession.syncEngine.quickSync(.photos)
                            await self.inSigSession.photosBatcher.cancelTask()
                        }
                    } label: {
                        Text("Stop sync")
                    }
                }
            }
        }
        .onAppear(perform: self.onGalleryViewAppear)
        .navigationViewStyle(StackNavigationViewStyle())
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
