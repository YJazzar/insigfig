//
//  PhotosBatcher.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/29/24.
//

import Foundation
import Photos

class PhotosBatcher: ObservableObject {
    private let syncEngine: SyncEngine
    private let dispatcher: DispatchQueue

    private var fetchedPhotos: PHFetchResult<PHAsset>?
    private var currentPhotoIndex: Int = 0
    private var processingAssets: [AssetRecord] = []

    var backgroundTask: DispatchWorkItem?
    var isBackgroundTaskCancelled: Bool {
        return self.backgroundTask?.isCancelled ?? true
    }

    init(syncEngine: SyncEngine) {
        self.syncEngine = syncEngine
        self.dispatcher = DispatchQueue(label: "PhotosBatcher", qos: .default)
        self.backgroundTask = self.getDispatchWorkItem()

        self.dispatcher.async(execute: self.backgroundTask!)
    }

    private func getDispatchWorkItem() -> DispatchWorkItem {
        return DispatchWorkItem {
            self.fetchPhotos()

            while !self.isBackgroundTaskCancelled {
                await self.syncEngine.quickSync(.photos)
                self.generateNextSetOfAssets()
            }
        }
    }

    /** Once we confirmed that we have permission to read user Photos, we'll fetch all the image assets on the device */
    private func fetchPhotos() {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.predicate = NSPredicate(format: "mediaType = %d || mediaType = %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        self.fetchedPhotos = PHAsset.fetchAssets(with: fetchOptions)
    }

    private func waitUntilImagesProcess() {}

    private func generateNextSetOfAssets() {
        let beginIndex = self.currentPhotoIndex
        let endIndex = self.currentPhotoIndex + 10

        for currentIndex in beginIndex ... endIndex {}

        self.currentPhotoIndex = endIndex + 1
    }
}
