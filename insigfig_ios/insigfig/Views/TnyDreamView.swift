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
    var fastInnerImg: UIImage?
    var fantasticInnerImg: UIImage?
    var isLoading: Bool

    init(_ id: Int, fastImg fastInnerImg: UIImage? = nil, goodImg fantasticInnerImg: UIImage? = nil) {
        self.id = id
        self.fastInnerImg = fastInnerImg
        self.fantasticInnerImg = fantasticInnerImg
        self.isLoading = false
    }

    func getImage() -> UIImage? {
        if let fantasticInnerImg {
            return fantasticInnerImg
        }
        if let fastInnerImg {
            return fastInnerImg
        }
        return nil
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
    @State private var lastLazyLoadedImage: Int? = nil
    @State var switchColor = false

    let screenWidth = UIScreen.main.bounds.size.width
    let screenHeight = UIScreen.main.bounds.size.height
    let imgWidth = min(UIScreen.main.bounds.size.width / 3, UIScreen.main.bounds.size.height / 5) + 3
    let imgHeight = min(UIScreen.main.bounds.size.width / 3, UIScreen.main.bounds.size.height / 5) + 5

    var body: some View {
        VStack {
            //                Button("Test who ami", action: {
            //                    Task {
            //                        let _ = await Server.sendGetReq(.whoamitest)
            //                    }
            //                })

            //            ScrollView {
            if self.shouldDisplayImage, let imageFetchResults {
                List {
                    ForEach(0 ... (imageFetchResults.count / 3), id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0 ..< 3) { column in
                                self.getImageView(row, column)
                                    .onAppear(perform: {
                                        Task {
                                            //                                                print("about to call lazyEvaluate on image: \(row * 3 + column)")
                                            self.lazyEvaluateImage(at: row * 3 + column)
                                        }
                                    })
                                    .id((row * 3 + column) as Int)
                            }
                        }.listRowSeparator(.hidden)
                    }.listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))

                }.frame(width: 400, height: 800)
                    .listStyle(.inset)
                    .onAppear {
                        self.switchColor.toggle()
                    }

            } else {
                Text("No Auth collected (or denied)")
            }
//        }
            Text(self.kratosClient.identity?.id ?? "no identity")
        }.onAppear(perform: self.photoAuthorization)
    }

    func getImageView(_ row: Int, _ column: Int) -> some View {
        let index = row * 3 + column
        let inBounds = index < (self.imageFetchResults?.count ?? 0)
        let imgFound = inBounds && index < self.insigImages.images.count ? self.insigImages.images[index] : nil

        return Group {
            if inBounds {
                if let imgFound {
                    if let innerImg = imgFound.getImage() {
                        Image(uiImage: innerImg)
                            .resizable()
                            .scaledToFill()
                            .frame(width: self.imgWidth, height: self.imgHeight)
                            .clipped()

                    } else {
                        Rectangle()
                            .fill(.gray)
                            .frame(width: self.imgWidth, height: self.imgHeight)
                    }
                }
            }
//            Text("Image \(index)")
        }
        .frame(width: self.imgWidth, height: self.imgHeight)
        .border(.black)
    }

    func getAllImages() {
        Task {
            guard self.shouldDisplayImage else { return }

            if self.shouldDisplayImage {
                // Get a list of all images
                let fetchResults = PHAsset.fetchAssets(with: .image, options: self.getImageFetchOptions())

                // Create the images array
                var newImgArr: [InsigImage] = []
                while newImgArr.count <= fetchResults.count {
                    newImgArr.append(InsigImage(newImgArr.count))
                }

                // Update UI
                self.insigImages.images = newImgArr
                self.imageFetchResults = fetchResults

                let imgTargetSize = CGSize(width: self.imgWidth, height: self.imgHeight)
                // Early load the first screen of images
                for index in 0 ..< fetchResults.count {
                    self.loadSingleImage(index, fetchResults.object(at: index), self.getImageRequestOptions(.fastFormat), imgTargetSize)
                }
            }
        }
    }

    func lazyEvaluateImage(at index: Int) {
        guard let fetchResults = self.imageFetchResults else { return }
        guard index < fetchResults.count else { return }
//        return;

        // Add the img object in the array if needed
        while self.insigImages.images.count <= index {
            self.insigImages.images.append(InsigImage(index))
        }

        let imgFound = self.insigImages.images[index]
        let imgTargetSize = CGSize(width: self.imgWidth, height: self.imgHeight)
        let imgLoadOptions = self.getImageRequestOptions(.highQualityFormat)

        if imgFound.fantasticInnerImg == nil {
            self.loadSingleImage(index, fetchResults.object(at: index), imgLoadOptions, imgTargetSize)
        }

        // Greedily evaluate nearby images
        if index > self.lastLazyLoadedImage ?? -1 {
            self.lastLazyLoadedImage = index
        }
    }

    func loadSingleImage(_ index: Int, _ asset: PHAsset, _ imgLoadOptions: PHImageRequestOptions, _ targetSize: CGSize) {
        let imgFound = self.insigImages.images[index]

        // If another thread/request is already processing this image, then don't do anything
        guard imgFound.isLoading == false else { return }

        // Only load the image if the quality that's being loaded hasn't been loaded yet
        if imgFound.fastInnerImg != nil, imgLoadOptions.deliveryMode == .fastFormat { return }
        if imgFound.fantasticInnerImg != nil, imgLoadOptions.deliveryMode == .highQualityFormat { return }

        if imgFound.isLoading == false {
            print("lazily loading \(index)")
            self.insigImages.images[index].isLoading = true
            PHImageManager
                .default()
                .requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFill, options: imgLoadOptions) { img, _ in
                    guard let img = img else { return }
                    if imgLoadOptions.deliveryMode == .highQualityFormat {
                        self.insigImages.images[index] = InsigImage(index, goodImg: img)
                        print("Loading highquality")
                    } else {
                        print("Loading low quality")
                        self.insigImages.images[index] = InsigImage(index, fastImg: img)
                    }
                }
        }
    }

    func getImageFetchOptions() -> PHFetchOptions {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        return fetchOptions
    }

    func getImageRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.deliveryMode = quality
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
