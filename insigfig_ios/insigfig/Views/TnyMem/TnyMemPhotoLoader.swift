//
//  TnyMemPhotoLoader.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/16/24.
//

import Foundation
import Photos

@MainActor public class TnyMemPhotoLoader {
    private var phAssetMap: [String: PHAsset] = [:]
    private var imgLoadOptions: PHImageRequestOptions!

    init() {
        self.imgLoadOptions = TnyMemPhotoLoader.getImageDataRequestOptions()
    }

    public static func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode? = nil) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.isNetworkAccessAllowed = true
        requestOptions.deliveryMode = quality ?? .fastFormat
        return requestOptions
    }

    // Used by the collection view to load the image data
    public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int, with assetRecord: AssetRecord, and identifier: String, imgResToLoad size: CGSize) {
        guard let asset = self.getAssetFromCache(from: identifier) else { return }
        cell.cellViewData.cancelOldRequest()
        cell.cellViewData.index = index

        let reqId = PHImageManager
            .default()
            .requestImage(
                for: asset,
                targetSize: size,
                contentMode: .aspectFill,
                options: self.imgLoadOptions
            ) { img, _ in
                guard let img = img else { return }
                guard index == cell.cellViewData.index else {
                    return
                }
                cell.cellViewData.setNewCellData(index: index, imageData: img, phAsset: asset, assetRecord: assetRecord)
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

    public func loadHighestResImageData(for cellData: TnyMemCellViewData) {
//        guard let index = cellData.index else { return }
//        guard let identifier = self.assets[index].originalIdentifier else { return }
//
//        Task {
//            // We use the cached version because that's the more persistent one.
//            // The cellData passed in is really just a temporary class that copies over the object from the cache
//            let cachedCellViewData = self.getCellViewDataFromCache(index: index)
//
//            guard let asset = self.loader.getAssetFromCache(from: identifier) else { return }
//            PHImageManager
//                .default()
//                .requestImage(
//                    for: asset,
//                    targetSize: PHImageManagerMaximumSize,
//                    contentMode: .aspectFit,
//                    options: TnyMemPhotoLoader.getImageDataRequestOptions(.highQualityFormat)
//                ) { img, _ in
//                    guard let img = img else { return }
//                    Task { @MainActor in
//                        cachedCellViewData.highResImageData = img
//                        cellData.copyData(from: cachedCellViewData)
//                    }
//                }
//        }
    }
}
