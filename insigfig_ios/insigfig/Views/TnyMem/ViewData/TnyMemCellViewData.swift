//
//  TnyMemCellViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import Combine
import Foundation
import Photos
import QuickLook
import UIKit

public class TnyMemCellViewData: ObservableObject {
    public var onCellDataUpdated: (() -> Void)?
    private(set) var index: Int?
    private(set) var imageData: UIImage?
    private(set) var phAsset: PHAsset?
    private(set) var assetRecord: AssetRecord?

    private(set) var requestID: PHImageRequestID?
//    private(set) var cancellableRequest: AnyCancellable?
    private(set) var cancellableRequest: QLThumbnailGenerator.Request?

    public func setOnUpdateHandler(onCellDataUpdated: @escaping () -> Void) {
        self.onCellDataUpdated = onCellDataUpdated
    }

    public func cancelOldRequestAndSetIndex(newIndex: Int?) {
        if let oldRequest = self.requestID {
            PHImageManager.default().cancelImageRequest(oldRequest)
            self.requestID = nil
        }

        if let oldRequest = self.cancellableRequest {
            PhotoUtils.cancelRequest(oldRequest)
            self.cancellableRequest = nil
        }

        self.index = newIndex

        // TODO: Find out that it's less intrusive if we don't clear out the images
        // Clearing them out causes the cell to turn black, which is a little unpleasant when scrolling quickly
        self.imageData = nil
    }

    public func setNewCellData(index: Int, imageData: UIImage?, phAsset: PHAsset?, assetRecord: AssetRecord) {
        assert(self.index == index, "Why are we loading in old stale data?")

        self.imageData = imageData
        self.phAsset = phAsset
        self.assetRecord = assetRecord
        self.onCellDataUpdated?()
    }

    public func setReqId(_ newID: PHImageRequestID) {
        self.requestID = newID
    }

    public func setAnyCancellableRequest(_ newRequest: QLThumbnailGenerator.Request?) {
        self.cancellableRequest = newRequest
    }

//    public func setAnyCancellableRequest(_ newRequest: AnyCancellable?) {
//        self.cancellableRequest = newRequest
//    }
}
