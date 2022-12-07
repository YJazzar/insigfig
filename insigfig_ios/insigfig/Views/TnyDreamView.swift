//
//  TnyDrmView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import PhotosUI
import SwiftUI

struct TnyDreamView: View {
    @EnvironmentObject var kratosClient: KratosClient

    @State private var shouldDisplayImage: Bool = false

    var body: some View {
        ZStack(alignment: .leading) {
            VStack {
//                Button("Test who ami", action: {
//                    Task {
//                        let _ = await Server.sendGetReq(.whoamitest)
//                    }
//                })

                self.getAllImages()
                Text(self.kratosClient.identity?.id ?? "no identity")
            }
        }
    }

    func getAllImages() -> some View {
        Task {
            self.photoAuthorization()
        }
        var images: [UIImage] = []

        if self.shouldDisplayImage {
            let PHmanager = PHImageManager.default()
            let fetchResult: PHFetchResult = PHAsset.fetchAssets(with: .image, options: self.getImageFetchOptions())

            for index in 0 ... min(fetchResult.count - 1, 15) {
                PHmanager.requestImage(for: fetchResult.object(at: index), targetSize: CGSize(width: 647, height: 375), contentMode: .aspectFill, options: self.getImageRequestOptions()) { img, _ in
                    // 3
                    guard let img = img else { return }
                    images.append(img)
                }
            }
        }

        return ScrollView {
            if self.shouldDisplayImage {
                List {
                    ForEach(images, id: \.self) { img in
                        Image(uiImage: img).border(.red)
                    }

                }.frame(width: 400, height: 800)
                    .listStyle(.inset)

            } else {
                Text("No Auth collected (or denied)")
            }
        }
    }

    func getImageFetchOptions() -> PHFetchOptions {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        return fetchOptions
    }

    func getImageRequestOptions() -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = true
        requestOptions.deliveryMode = .fastFormat
        return requestOptions
    }

    func photoAuthorization() {
        let status = PHPhotoLibrary.authorizationStatus()
        switch status {
        case .authorized:
            Task { @MainActor in self.shouldDisplayImage = true }
        case .restricted, .denied:
            print("Photo Auth restricted or denied")
        case .notDetermined:
            print("requesting photo Auth")
            self.requestPhotoAuth()
        default:
            print("other case")
        }
    }

    func requestPhotoAuth() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite, handler: { status in
            switch status {
            case .authorized:
                Task { @MainActor in self.shouldDisplayImage = true }
            case .restricted, .denied:
                print("Photo Auth restricted or denied")
            case .notDetermined:
                print("Photo Auth still not determined")
            default:
                print("other case")
            }
        })
    }
}

struct TnyDrmView_Previews: PreviewProvider {
    static var previews: some View {
        TnyDreamView()
    }
}
