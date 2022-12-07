//
//  TnyDrmView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import PhotosUI
import SwiftUI

struct InsigImage: Identifiable {
    var id: Int
    var innerImg: UIImage?

    init(_ id: Int, _ img: UIImage? = nil) {
        self.id = id
        self.innerImg = img
    }
}

class ImagesModel: ObservableObject {
    @Published var images: [InsigImage] = []
}

struct TnyDreamView: View {
    @EnvironmentObject var kratosClient: KratosClient

    @State private var shouldDisplayImage: Bool = false {
        didSet {
            if self.shouldDisplayImage == true {
                self.getAllImages()
            }
        }
    }

//    @State private var insigImagesOld: [InsigImage] = []
    @StateObject private var insigImages: ImagesModel = .init()
    @State private var imageFetchResults: PHFetchResult<PHAsset>?

    let screenWidth = UIScreen.main.bounds.size.width
    let screenHeight = UIScreen.main.bounds.size.height
    let imgWidth = UIScreen.main.bounds.size.width / 3
    let imgHeight = UIScreen.main.bounds.size.height / 5

    var body: some View {
        VStack {
//                Button("Test who ami", action: {
//                    Task {
//                        let _ = await Server.sendGetReq(.whoamitest)
//                    }
//                })

            ScrollView {
                if self.shouldDisplayImage, let imageFetchResults {
                    List {
                        ForEach(0 ... (imageFetchResults.count / 3), id: \.self) { row in
                            HStack {
                                ForEach(0 ... 2, id: \.self) { column in
                                    self.getImageView(row, column)
                                        .onAppear(perform: {
                                            print("about to call lazyEvaluate on image: \(row * 3 + column)")
                                            self.lazyEvaluateImage(at: row * 3 + column)

                                        })

//                                    EmptyView()
                                }
                            }.listRowSeparator(.hidden)
                        }

                    }.frame(width: 400, height: 800)
                        .listStyle(.inset)

                } else {
                    Text("No Auth collected (or denied)")
                }
            }.onAppear(perform: self.photoAuthorization)
            Text(self.kratosClient.identity?.id ?? "no identity")
        }
    }

    func getImageView(_ row: Int, _ column: Int) -> some View {
        let index = row * 3 + column
        let inBounds = index < (self.imageFetchResults?.count ?? 0)
        let imgFound = inBounds && index < self.insigImages.images.count ? self.insigImages.images[index] : nil

        //        else {
        //                                        print("IOOR. row: \(row), column: \(column), calced: \(index), count: \(self.insigImages.count)")
        //                                    }

        return VStack {
            if let imgFound {
                if let innerImg = imgFound.innerImg {
                    Image(uiImage: innerImg)
                        .border(.red)
                        .frame(width: self.imgWidth, height: self.imgHeight - 10)
                    //                    EmptyView()
                }
            } else if inBounds {
                Rectangle()
                    .fill(.red)
                    .frame(width: self.imgWidth, height: self.imgHeight)
            }
            Text("Image \(index)")
        }.frame(width: self.imgWidth, height: self.imgHeight)
    }

    func getAllImages() {
        Task {
            guard self.shouldDisplayImage else { return }

            if self.shouldDisplayImage {
                // Get a list of all images
                self.imageFetchResults = PHAsset.fetchAssets(with: .image, options: self.getImageFetchOptions())
            }

//            if let fetchResults = self.imageFetchResults {
//                let PHmanager = PHImageManager.default()
//                let reqWidth = self.screenWidth / 3
//                let reqHeight = self.screenHeight / 5
//
//                // Load each image in
//                for index in 0 ... min(fetchResults.count - 1, 4000000) {
//                    PHmanager.requestImage(for: fetchResults.object(at: index), targetSize: CGSize(width: reqWidth, height: reqHeight), contentMode: .aspectFill, options: self.getImageRequestOptions()) { img, _ in
//                        // 3
//                        guard let img = img else { return }
//                        self.insigImages.append(.init(index, img))
//                    }
//                }
//            }
        }
    }

    func lazyEvaluateImage(at index: Int) {
        guard let fetchResults = self.imageFetchResults else { return }
        guard index < fetchResults.count else { return }

        // Add the img object in the array if needed
        while self.insigImages.images.count <= index {
            self.insigImages.images.append(InsigImage(index))
        }

        var imgFound = self.insigImages.images[index]
        let imgTargetSize = CGSize(width: self.imgWidth, height: self.imgHeight)
        let imgLoadOptions = self.getImageRequestOptions()

        if imgFound.innerImg == nil {
            print("lazy loading \(index)")
            PHImageManager
                .default()
                .requestImage(for: fetchResults.object(at: index), targetSize: imgTargetSize, contentMode: .aspectFit, options: imgLoadOptions) { img, _ in
                    guard let img = img else { return }
                    self.insigImages.images[index] = InsigImage(index, img)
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
        requestOptions.isSynchronous = false
        requestOptions.deliveryMode = .highQualityFormat
        return requestOptions
    }

    func photoAuthorization() {
        let status = PHPhotoLibrary.authorizationStatus()
        switch status {
        case .authorized:
            Task { @MainActor in self.shouldDisplayImage = true }

//              return true
        case .restricted, .denied:
            print("Photo Auth restricted or denied")
        case .notDetermined:
            print("requesting photo Auth")
            self.requestPhotoAuth()
        default:
            print("other case")
        }
//        return false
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
            .environmentObject(KratosClient())
    }
}
