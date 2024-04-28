//
//  PhotoActions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/26/23.
//

import Combine
import Foundation
import Photos
import QuickLook
import UIKit

public enum PhotoUtils {
    public static func getImageURL(asset: PHAsset, callback: @escaping (URL?) -> Void) {
        // Load metadata
        let options = PHContentEditingInputRequestOptions()
        options.isNetworkAccessAllowed = true
        asset.requestContentEditingInput(with: options) { (contentEditingInput: PHContentEditingInput?, _) in
            var url: URL?
            if contentEditingInput?.mediaType == .image {
                url = contentEditingInput?.fullSizeImageURL
            } else {
                url = (contentEditingInput?.audiovisualAsset as? AVURLAsset)?.url
            }

            assert(url != nil, "What type of asset are we trying to get the URL for? It's likely an unhandled type")
            callback(url)
        }
    }

    public static func getImageURL(asset: PHAsset) async -> URL? {
        await withCheckedContinuation { continuation in
            PhotoUtils.getImageURL(asset: asset) {
                continuation.resume(returning: $0)
            }
        }
    }

    /// Given a local identifier (from a PHAsset), we load the data in
    public static func loadImageData(identifier: String) async -> Data? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject else { return nil }
        guard let assetUrl = await PhotoUtils.getImageURL(asset: asset) else { return nil }

        // Load the image data
        do {
            return try Data(contentsOf: assetUrl)
        } catch {
            _ = InSigError.create(
                title: "Failed to load the image data for a PHAsset",
                msg: "A PHAsset was being loaded, but something went wrong. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
        return nil
    }

    public static func loadImageData(codedAsset codedRecord: CR_AssetRecord) async -> Data? {
        if codedRecord.isClonedAsset == true {
            return PhotoUtils.loadClonedAssetData(type: codedRecord.assetType, fileName: codedRecord.fileName)
        }

        guard let originalIdentifier = codedRecord.originalIdentifier else { return nil }
        return await PhotoUtils.loadImageData(identifier: originalIdentifier)
    }

    // Note: It's a Main Actor because it access some parts of the AssetRecord
    @MainActor public static func loadImageData(assetRecord record: AssetRecord) async -> Data? {
        if record.isClonedAsset == true {
            return PhotoUtils.loadClonedAssetData(type: record.assetType, fileName: record.fileName)
        }

        guard let originalIdentifier = record.originalIdentifier else { return nil }
        return await PhotoUtils.loadImageData(identifier: originalIdentifier)
    }

    public static func loadClonedAssetData(type assetType: AssetRecordType, fileName: String?) -> Data? {
        if assetType == .image, let fileName {
            // Get the URL that we need to load from
            let urlToLoad = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)

            guard FileManager.default.fileExists(atPath: urlToLoad.path) else {
                _ = InSigError.create(
                    title: "Failed to load a AssetRecord because the input URL does not actually exist on the device",
                    msg: "It looks like the image data never actually copied over successfully",
                    inner_err: ""
                )
                return nil
            }

            guard urlToLoad.isFileURL else {
                _ = InSigError.create(
                    title: "Failed to load a AssetRecord because the input URL was not a file",
                    msg: "For some reason the input URL was a directory, rather than a file",
                    inner_err: ""
                )
                return nil
            }

            // Load the data
            do {
                return try Data(contentsOf: urlToLoad)
            } catch {
                _ = InSigError.create(
                    title: "Failed to load a AssetRecord",
                    msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                    inner_err: String(describing: error)
                )
            }
        }

        if assetType == .video {
            return UIImage(named: "play.circle")?.pngData() ?? nil
        }

//        AssetRecord.logger.error("Could not load a AssetRecord's data")
        return nil
    }

//    private static func loadVideoMetadata(_ contentEditingInput: PHContentEditingInput?) {
//        // Load metadata
//        Task {
//            do {
//                var videoMetadata: [String: Any] = [:]
//                var index = 0
//                for format in try await contentEditingInput!.audiovisualAsset!.load(.availableMetadataFormats) {
//                    videoMetadata[String(describing: index)] = String(describing: try await contentEditingInput!.audiovisualAsset!.loadMetadata(for: format))
//                    index = index + 1
//                }
//
//                Task { @MainActor [videoMetadata] in
//                    self.metadata = videoMetadata
//                }
//            }
//            catch {
//                print("Error occurred while retrieving video metadata and URL: \(error)")
//            }
//        }
//    }

//    public static func load(withAsset asset: PHAsset) {
//        // Fetch metadata and URL
//
//        switch asset.mediaType {
//        case .image:
//            PhotoUtils.loadImage(withAsset: asset)
//        case .video:
//            PhotoUtils.loadVideo(withAsset: asset)
//        default:
//            _ = InSigError.create(
//                title: "Could not load the asset details",
//                msg: "Most likely it's an unknown type.",
//                inner_err: "Here's the asset: \(String(describing: asset))"
//            )
//        }
//    }
//
//    /** Once we have a new asset, loads whatever metadata we can find, and tries to locate the resource URL and the actual image */
//    private static func loadImage(withAsset asset: PHAsset) {
//        let imageRequestOptions = PHImageRequestOptions()
//        imageRequestOptions.isSynchronous = false
//        imageRequestOptions.isNetworkAccessAllowed = true
//        imageRequestOptions.deliveryMode = .opportunistic
//
//        // Load the actual image. Note, this will run asynchronously
//        PHImageManager
//            .default()
//            .requestImage(
//                for: asset,
//                targetSize: PHImageManagerMaximumSize,
//                contentMode: .aspectFill,
//                options: imageRequestOptions,
//                resultHandler: { (img: UIImage?, _: [AnyHashable: Any]?) in
//                    self.image = img
//                    self.showExpandedImage = true
//                    PhotoUtils.loadMetadata()
//                }
//            )
//    }
//
//    /** If the current PHAsset is a video, load the URL associated with the video + metadata  */
//    private static func loadVideo(withAsset asset: PHAsset) {
//        let videoRequestOptions = PHVideoRequestOptions()
//        videoRequestOptions.version = .original
//        videoRequestOptions.isNetworkAccessAllowed = true
//        videoRequestOptions.deliveryMode = .highQualityFormat
//
//        // Load the video
//        PHImageManager
//            .default()
//            .requestAVAsset(
//                forVideo: asset,
//                options: videoRequestOptions,
//                resultHandler: { (asset: AVAsset?, _: AVAudioMix?, _: [AnyHashable: Any]?) in
//                    Task { @MainActor in
//                        if let urlAsset = asset as? AVURLAsset {
//                            let localVideoUrl: URL = urlAsset.url as URL
//                            self.imageURL = localVideoUrl
//                            PhotoUtils.loadMetadata()
//                            self.showExpandedImage = true
//                        }
//                        else {
//                            self.imageURL = nil
//                        }
//                    }
//                }
//            )
//    }
//
//
//
}

public extension PhotoUtils {
    private static var cancellables = Set<AnyCancellable>()

//    static func fastLoadClonedAssetData(type assetType: AssetRecordType, fileName: String?, imgResToLoad size: CGSize, onCompleted: @escaping (UIImage?) -> Void) -> AnyCancellable? {
//        if let fileName, assetType == .image {
//            // Get the URL that we need to load from
//            let urlToLoad = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)
//
//            // Create the publisher (has it's own line so we can send to it later on
//            let publisher = PassthroughSubject<Void, Never>()
//
//            // Create the pipeline of how to load the better image after a delay
//            // The return value of the .sink is an AnyCancellable publisher that can be cancelled by the caller
//            let anyCancellable = publisher
//                .delay(for: 0.15, scheduler: RunLoop.main)
//                .sink(receiveValue: { _ in
//                    let loadedData = PhotoUtils.thumbnail(withContentsOfURL: urlToLoad, maxPixelSize: size.width)
//                    onCompleted(loadedData)
//                })
//
//            // make sure we store a reference to the publisher so it doesn't go out of memory
//            anyCancellable.store(in: &PhotoUtils.cancellables)
//
//            // Load the low-quality version of the image and send it back to the caller
//            let loadedData = PhotoUtils.thumbnail(withContentsOfURL: urlToLoad, maxPixelSize: size.width / 2)
//            onCompleted(loadedData)
//
//            // Start the delayed publisher and return the cancel handler
//            publisher.send()
//            return anyCancellable
//        } else if let fileName, assetType == .video {
//            onCompleted(nil)
//            // Get the URL that we need to load from
//            let url = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)
//            let asset = AVAsset(url: url)
//            let imageGenerator = AVAssetImageGenerator(asset: asset)
//            imageGenerator.appliesPreferredTrackTransform = true
//            imageGenerator.maximumSize = size
//
//            // Create the publisher (has it's own line so we can send to it later on
//            let publisher = PassthroughSubject<CGImage, Never>()
//
//            // Create the pipeline of how to load the better image after a delay
//            // The return value of the .sink is an AnyCancellable publisher that can be cancelled by the caller
//            let anyCancellable = publisher
//                .receive(on: RunLoop.main)
//                .sink(receiveValue: { cgImageData in
//                    onCompleted(UIImage(cgImage: cgImageData))
//                })
//
//            // make sure we store a reference to the publisher so it doesn't go out of memory
//            anyCancellable.store(in: &PhotoUtils.cancellables)
//
//            // Start the publisher and return the cancel handler
//            imageGenerator.generateCGImageAsynchronously(for: .zero) { cgImageData, _, _ in
//                if let cgImageData {
//                    publisher.send(cgImageData)
//                }
//            }
//
//            return anyCancellable
//        }
//
//        onCompleted(nil)
//        return nil
//    }

    static func fastLoadClonedAssetData(type assetType: AssetRecordType, fileName: String?, imgResToLoad size: CGSize, onCompleted: @escaping (UIImage?) -> Void) -> QLThumbnailGenerator.Request? {
        onCompleted(nil)
        if let fileName {
            // Get the URL that we need to load from
            let urlToLoad = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)

            return PhotoUtils.generateThumbnailRepresentation(url: urlToLoad, size: size, updateHandler: onCompleted)
        }

        return nil
    }

    static func cancelRequest(_ anyThing: AnyCancellable) {
        anyThing.cancel()
        PhotoUtils.cancellables.remove(anyThing)
    }

    static func cancelRequest(_ request: QLThumbnailGenerator.Request) {
        QLThumbnailGenerator.shared.cancel(request)
    }

    static func generateThumbnailRepresentation(
        url: URL,
        size: CGSize,
        scale: CGFloat = UIScreen.main.scale,
        updateHandler: @escaping (UIImage?) -> Void
    ) -> QLThumbnailGenerator.Request {
        // Create the thumbnail request.
        let request = QLThumbnailGenerator.Request(fileAt: url,
                                                   size: size,
                                                   scale: scale,
                                                   representationTypes: .thumbnail)

        // Retrieve the singleton instance of the thumbnail generator and generate the thumbnails.
        let generator = QLThumbnailGenerator.shared
        generator.generateRepresentations(for: request) { thumbnail, _, error in
            DispatchQueue.main.async {
                if let error {
                    print(error)
                }
//                assert(error == nil)
                if let uiImage = thumbnail?.uiImage {
                    updateHandler(uiImage)
                }
            }
        }
        return request
    }

    static func thumbnail(withContentsOfURL URL: URL, maxPixelSize: CGFloat) -> UIImage? {
        guard let imageSource = CGImageSourceCreateWithURL(URL as CFURL, nil) else {
            assertionFailure("Cannot create image source")
            return nil
        }

        let imageOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: kCFBooleanTrue!,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: kCFBooleanTrue!,
        ]

        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, imageOptions as CFDictionary) else {
            return nil
        }

        let result = UIImage(cgImage: thumbnail)
        return result
    }
}
