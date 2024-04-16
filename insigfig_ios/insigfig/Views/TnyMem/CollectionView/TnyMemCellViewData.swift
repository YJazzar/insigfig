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

    public func cancelOldRequest() {
        if let oldRequest = self.requestID {
            PHImageManager.default().cancelImageRequest(oldRequest)
        }
    }

    public func setNewCellData(index: Int, imageData: UIImage, phAsset: PHAsset, assetRecord: AssetRecord) {
        assert(self.index == index, "Why are we loading in old stale data?")

        self.imageData = imageData
        self.phAsset = phAsset
        self.assetRecord = assetRecord
    }

    public func setReqId(_ newID: PHImageRequestID) {
        self.requestID = newID
    }
}
