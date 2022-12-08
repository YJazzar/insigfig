//
//  GalleryView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/7/22.
//

import PhotosUI
import SwiftUI

struct GalleryView: View {
    @State var images: [InsigImage] = []

    @State var photoAuthorizationStatus: PHAuthorizationStatus?

    var body: some View {
        Group {
            if self.photoAuthorizationStatus == .authorized {
                GalleryViewControllerRepresentable()
            }

            if self.photoAuthorizationStatus == .notDetermined {
                ProgressView()
            }

            if self.photoAuthorizationStatus != .authorized && self.photoAuthorizationStatus != .notDetermined {
                Text("Check your settings and make sure the app has access to all your photos")
                    .padding(10)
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
        DispatchQueue.main.asyncAfter(deadline: .now()) {
            self.photoAuthorizationStatus = newStatus
        }
    }
}

struct GalleryView_Previews: PreviewProvider {
    static var previews: some View {
        GalleryView(images: [])
    }
}
