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
    public var onClearImageData: (() -> Void)?
    public var onVideoLengthUpdated: (() -> Void)?

    private(set) var index: Int?
    private(set) var imageData: UIImage?
    private(set) var phAsset: PHAsset?
    private(set) var assetRecord: AssetRecord?
    private(set) var videoDuration: String?

    private(set) var requestID: PHImageRequestID?
    private(set) var cancellableRequest: QLThumbnailGenerator.Request?
    private(set) var videoDurationPublisher: AnyCancellable?

    public func setHandlers(
        onCellDataUpdated: @escaping () -> Void,
        onClearImageData: @escaping () -> Void,
        onVideoLengthUpdated: @escaping () -> Void
    ) {
        self.onCellDataUpdated = onCellDataUpdated
        self.onClearImageData = onClearImageData
        self.onVideoLengthUpdated = onVideoLengthUpdated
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

        self.videoDurationPublisher?.cancel()
        self.videoDurationPublisher = nil

        self.index = newIndex

        // TODO: Find out that it's less intrusive if we don't clear out the images
        // Clearing them out causes the cell to turn black, which is a little unpleasant when scrolling quickly
        self.imageData = nil
        self.onClearImageData?()
    }

    func formatted(interval: TimeInterval?) -> String? {
        guard let interval, interval > 0 else { return nil }

        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = interval > 60 * 60 ? [.hour, .minute, .second] : [.minute, .second]
        formatter.zeroFormattingBehavior = .pad // Keep any zeros
        return formatter.string(from: interval)
    }

    public func setNewCellData(index: Int, imageData: UIImage?, phAsset: PHAsset?, assetRecord: AssetRecord) {
        assert(self.index == index, "Why are we loading in old stale data?")

        // Set the data that we can show right away
        self.imageData = imageData
        self.phAsset = phAsset
        self.assetRecord = assetRecord
        self.videoDuration = self.formatted(interval: phAsset?.duration)
        self.onCellDataUpdated?()

//        self.videoDurationPublisher?.cancel()
//        self.videoDurationPublisher = nil
//        if assetRecord.assetType == .video {
//            self.videoDurationPublisher = self.performAsyncActionAsFutureWithParameter()
//                .sink(receiveValue: { newValue in
//                    self.videoDuration = newValue
//                    self.onVideoLengthUpdated?()
//                })
//        }
    }

    func performAsyncActionAsFutureWithParameter() -> Future<Int, Never> {
        return Future { promise in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                let rn = Int.random(in: 1 ... 10)
                promise(Result.success(rn))
            }
        }
    }

    public func setReqId(_ newID: PHImageRequestID) {
        self.requestID = newID
    }

    public func setAnyCancellableRequest(_ newRequest: QLThumbnailGenerator.Request?) {
        self.cancellableRequest = newRequest
    }
}
