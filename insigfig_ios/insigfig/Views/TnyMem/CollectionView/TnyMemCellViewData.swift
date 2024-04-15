//
//  TnyMemCellViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import Foundation
import Photos
import UIKit

public class TnyMemCellViewData: ObservableObject {
    @Published public var index: Int?
    @Published public var imageData: UIImage?
    var phAsset: PHAsset?
    var assetRecord: AssetRecord?
    var requestID: PHImageRequestID?

    public func setImage(index: Int, image: UIImage) {
        self.index = index
        self.imageData = image
    }

//    public func copyData(from cellData: TnyMemCellViewData) {
//        self.cancelOldRequest()
//
//        self.index = cellData.index
//        self.imageData = cellData.imageData
//        self.highResImageData = cellData.highResImageData
//        self.isHighQualityImageLoaded = cellData.isHighQualityImageLoaded
//        self.phAsset = cellData.phAsset
//        self.codedAsset = cellData.codedAsset
//    }

    public func cancelOldRequest() {
        if let oldRequest = self.requestID {
            PHImageManager.default().cancelImageRequest(oldRequest)
        }
    }

    public func setNewCellData(index: Int, imageData: UIImage, phAsset: PHAsset, assetRecord: AssetRecord) {
        self.index = index
        self.imageData = imageData
        self.phAsset = phAsset
        self.assetRecord = assetRecord
    }

    public func setReqId(_ newID: PHImageRequestID) {
        self.requestID = newID
    }
}
