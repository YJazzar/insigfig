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
    private static var logger = LoggerFactory("PhotoUtils")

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
        assert(codedRecord.clientProps != nil, "This shouldn't happen unless the coded record was created by decoding the object (rather than creating it manually in the toCodable() implementation)")
        if codedRecord.clientProps?.isClonedAsset == true {
            return PhotoUtils.loadClonedAssetData(type: codedRecord.assetType, fileName: codedRecord.fileName)
        }

        guard let originalIdentifier = codedRecord.originalIdentifier else { return nil }
        return await PhotoUtils.loadImageData(identifier: originalIdentifier)
    }

    // Note: It's a Main Actor because it access some parts of the AssetRecord
    @MainActor public static func loadImageData(assetRecord record: AssetRecord) async -> Data? {
        if record.clientProps?.isClonedAsset == true {
            return PhotoUtils.loadClonedAssetData(type: record.assetType, fileName: record.clientProps?.fileName)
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

        self.logger.error("Could not load a cloned AssetRecord's data")
        return nil
    }
}

public extension PhotoUtils {
    static func fastLoadClonedAssetData(type assetType: AssetRecordType, fileName: String?, imgResToLoad size: CGSize, onCompleted: @escaping (UIImage?) -> Void) -> QLThumbnailGenerator.Request? {
        onCompleted(nil)
        guard let fileName else { return nil }

        // Get the URL that we need to load from
        let urlToLoad = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)
        return PhotoUtils.generateThumbnailRepresentation(url: urlToLoad, size: size, updateHandler: onCompleted)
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
                    _ = InSigError.create(
                        title: "Error while creating a thumbnail",
                        msg: "This happened for the url: \(url.absoluteString)",
                        inner_err: String(describing: error)
                    )
                }
                if let uiImage = thumbnail?.uiImage {
                    updateHandler(uiImage)
                }
            }
        }
        return request
    }
}
