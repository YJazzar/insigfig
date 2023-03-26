////
////  PhotoActions.swift
////  insigfig
////
////  Created by Yousuf Jazzar on 3/26/23.
////
//
// import Foundation
// import Photos
// import UIKit
//
// public class PhotoUtils {
//    public static func load(withAsset asset: PHAsset) {
//        // Fetch metadata and URL
//
//        switch asset.mediaType {
//        case .image:
//            PhotoUtils.loadImage(withAsset: asset)
//        case .video:
//            PhotoUtils.loadVideo(withAsset: asset)
//        default:
//            _ = InSigError(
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
//                    self.loadMetadata()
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
//    private static func loadMetadata(asset: PHAsset) {
//        // Load metadata
//        let options = PHContentEditingInputRequestOptions()
//        options.isNetworkAccessAllowed = true
//        asset.requestContentEditingInput(with: options) { (contentEditingInput: PHContentEditingInput?, _) in
//
//            if contentEditingInput?.mediaType == .image {
//                let fullImage = CIImage(contentsOf: contentEditingInput!.fullSizeImageURL!)
//                self.metadata = fullImage?.properties
//                self.imageURL = contentEditingInput!.fullSizeImageURL
//            }
//            else {
//                self.loadVideoMetadata(contentEditingInput)
//            }
//        }
//    }
//
//    private func loadVideoMetadata(_ contentEditingInput: PHContentEditingInput?) {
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
// }
