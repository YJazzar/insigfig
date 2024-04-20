//
//  TnyMemPhotoLoader.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/16/24.
//

import Foundation
import Photos
import UIKit

@MainActor public class TnyMemPhotoLoader {
    private var phAssetMap: [String: PHAsset] = [:]
    private var imgLoadOptions: PHImageRequestOptions!

    init() {
        self.imgLoadOptions = TnyMemPhotoLoader.getImageDataRequestOptions()
    }

    public func recomputeCaches(using assetRecords: [AssetRecord]) {
        Task(priority: .medium) {
            // Split the array into batches to avoid fetching too many assets
            let chunkSize = 50
            let assetRecordBatches = stride(from: 0, to: assetRecords.count, by: chunkSize).map {
                Array(assetRecords[$0 ..< min($0 + chunkSize, assetRecords.count)])
            }

            for assetBatch in assetRecordBatches {
                // For each batch, collect the record identifiers to fetch the PHAssets for
                var identifiersToFetch: [String] = []
                for singleAsset in assetBatch {
                    guard let localIdentifier = singleAsset.originalIdentifier else { continue }
                    identifiersToFetch.append(localIdentifier)
                }

                // Look up the PHAssets, and then add them to the cache map
                let fetchedPHAssets = PHAsset.fetchAssets(withLocalIdentifiers: identifiersToFetch, options: nil)
                await MainActor.run {
                    for index in 0 ..< fetchedPHAssets.count {
                        let foundPHAsset = fetchedPHAssets.object(at: index)
                        self.phAssetMap[foundPHAsset.localIdentifier] = foundPHAsset
                    }
                }
            }
        }
    }

    public static func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode? = nil) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.isNetworkAccessAllowed = true
        requestOptions.deliveryMode = quality ?? .opportunistic
        requestOptions.resizeMode = .fast
        requestOptions.allowSecondaryDegradedImage = true
        return requestOptions
    }

    // Used by the collection view to load the image data
    public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int, with assetRecord: AssetRecord, and identifier: String, imgResToLoad size: CGSize) {
        guard let phAsset = self.getAssetFromCache(from: identifier) else { return }
        cell.cellViewData.cancelOldRequestAndSetIndex(newIndex: index)

        let reqId = PHImageManager
            .default()
            .requestImage(
                for: phAsset,
                targetSize: size,
                contentMode: .aspectFill,
                options: self.imgLoadOptions
            ) { img, _ in
                guard let img = img else { return }
                guard index == cell.cellViewData.index else {
                    return
                }
                cell.cellViewData.setNewCellData(index: index, imageData: img, phAsset: phAsset, assetRecord: assetRecord)
            }

        cell.cellViewData.setReqId(reqId)
    }

    public func getAssetFromCache(from identifier: String) -> PHAsset? {
        if let asset = self.phAssetMap[identifier] {
            return asset
        }

        if let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject {
            self.phAssetMap[identifier] = asset
            return asset
        }

        return nil
    }

    public func loadHighestResImageData(at index: Int, with assetRecord: AssetRecord, and identifier: String) async -> UIImage? {
        guard let phAsset = self.getAssetFromCache(from: identifier) else { return nil }

        return await withCheckedContinuation { continuation in
            let _reqId = PHImageManager
                .default()
                .requestImage(
                    for: phAsset,
                    targetSize: PHImageManagerMaximumSize,
                    contentMode: .aspectFit,
                    options: Self.getImageDataRequestOptions(.highQualityFormat)
                ) { img, _ in

                    continuation.resume(returning: img)
                }
        }
    }
}
