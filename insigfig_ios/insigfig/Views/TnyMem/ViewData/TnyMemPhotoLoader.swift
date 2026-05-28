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

    // Used by the collection view to load the image data
    public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int, with assetRecord: AssetRecord, imgResToLoad size: CGSize) {
        cell.cellViewData.cancelOldRequestAndSetIndex(newIndex: index)

        if assetRecord.clientProps?.isClonedAsset == true {
            // Otherwise it's a cloned asset
            let reqId = PhotoUtils.fastLoadClonedAssetData(type: assetRecord.assetType, fileName: assetRecord.clientProps?.fileName, imgResToLoad: size) { uiImage in
                guard cell.cellViewData.index == index else { print("Cancelling load"); return }
                cell.cellViewData.setNewCellData(index: index, imageData: uiImage, phAsset: nil, assetRecord: assetRecord)
            }
            cell.cellViewData.setAnyCancellableRequest(reqId)
            return
        }

        // If it's an image we have stored locally
        if let identifier = assetRecord.originalIdentifier,
           let phAsset = self.getAssetFromCache(from: identifier),
           assetRecord.clientProps?.isClonedAsset == false
        {
            guard let phAsset = self.getAssetFromCache(from: identifier) else { return }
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
            return
        }

        //fatalError("What are we trying to load?? An asset is either cloned, or it's supposed to exist on the device")
    }

    public func loadHighestResImageData(at index: Int, with assetRecord: AssetRecord) async -> UIImage? {
        assert(assetRecord.clientProps != nil)

        // Otherwise it's a cloned asset
        if assetRecord.clientProps?.isClonedAsset == true,
           let data = await PhotoUtils.loadImageData(assetRecord: assetRecord)
        {
            return UIImage(data: data)
        }

        // If it's an image we have stored locally
        if let identifier = assetRecord.originalIdentifier,
           let phAsset = self.getAssetFromCache(from: identifier)
        {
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

        // Otherwise it's a cloned asset
        fatalError("What are we trying to load?? An asset is either cloned, or it's supposed to exist on the device")
    }

    public func getVideoPlayer(for assetRecord: AssetRecord) async -> URL? {
        // If it's an image we have stored locally
        if let identifier = assetRecord.originalIdentifier,
           let phAsset = self.getAssetFromCache(from: identifier)
        {
            return await withCheckedContinuation { continuation in
                PHCachingImageManager().requestAVAsset(
                    forVideo: phAsset,
                    options: nil,
                    resultHandler: { (avAsset: AVAsset?, _: AVAudioMix?, _: [AnyHashable: Any]?) in
                        let avAsset = avAsset as? AVURLAsset
                        let url: URL? = avAsset?.url
//                        let player = AVPlayer(URL: avAsset.URL)

                        continuation.resume(returning: url)
                    }
                )
            }
        }

        // Otherwise it's a cloned asset
        assert(assetRecord.clientProps != nil)
        assert(assetRecord.clientProps?.isClonedAsset == true)
        if let fileName = assetRecord.clientProps?.fileName {
            return FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)
        }

        return nil
    }
}
