//
//  PhotosBatcher.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/29/24.
//

import CoreData
import Foundation
import Photos

actor PhotosBatcher: ObservableObject {
    private let logger = LoggerFactory("PhotosBatcher")

    private var task: Task<Void, Never>? = nil
    private let syncEngine: SyncEngine
    private var currentPhotoIndex: Int = 0

    private static let MAX_UNSYNCED_ASSETS = 100

    var isTaskCancelled: Bool {
        self.logger.trace("Checking if task is cancelled. Task.isCancelled = \(Task.isCancelled)")
        return Task.isCancelled
    }

    var isTaskActive: Bool {
        self.logger.trace("Checking if we have a task handle. PhotosBatcher.task = \(String(describing: self.task))")
        return self.task != nil
    }

    init(syncEngine: SyncEngine) {
        self.syncEngine = syncEngine
        self.logger.trace("Creating a new instance of PhotosBatcher")
    }

    public func startBatching() async {
        guard self.task == nil || self.task?.isCancelled == true else { return }

        self.task = Task {
            self.logger.trace("Starting to batch create/sync new asset records")

            let vc = InSigfigPersistenceController.getNewBackgroundContext()
            let fetchedAssetRecordMap = await self.fetchAssetRecords(vc)
            let fetchedPhotos = self.fetchPhotos()

            self.logger.info("Total AssetRecords found: \(fetchedAssetRecordMap.map.count)")
            self.logger.info("Total photos found: \(fetchedPhotos.count)")

            while !self.isTaskCancelled {
                self.logger.trace("Attempting to send new AssetRecords to server")

                // Sync once before just in case there's unsynced data
//                let syncError = await self.syncEngine.sendChangesToServer(.photos)
//                guard syncError == nil else {
//                    self.logger.error("Could not continue syncing assets due to an encountered error")
//                    return
//                }

                guard await self.generateNextSetOfAssets(vc, fetchedAssetRecordMap, fetchedPhotos) > 0 else { return }
            }
        }
    }

    public func cancelTask() {
        self.task?.cancel()
        self.task = nil
    }

    private func fetchAssetRecords(_ vc: NSManagedObjectContext) async -> AssetRecordMap {
        let fetchRequest = AssetRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "rawAssetDescriptor == %@",
            AssetRecordDescriptor.photosAsset.rawValue
        )

        let allAssetsMap = await vc.perform {
            let allAssets = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: fetchRequest)
            let recordMap: AssetRecordMap = .init()

            for assetRecord in allAssets {
                guard let assetRecordIdentifier = assetRecord.originalIdentifier else { continue }
                recordMap.map[assetRecordIdentifier] = assetRecord.objectID
            }

            return recordMap
        }

        self.logger.trace("Created a map of existing records.")

        return allAssetsMap
    }

    private func fetchPhotos() -> PHFetchResult<PHAsset> {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
//        fetchOptions.predicate = NSPredicate(format: "mediaType = %d || mediaType = %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        return PHAsset.fetchAssets(with: fetchOptions)
    }

    private func generateNextSetOfAssets(
        _ vc: NSManagedObjectContext,
        _ fetchedAssetRecords: AssetRecordMap,
        _ fetchedPhotos: PHFetchResult<PHAsset>
    ) async -> Int {
        // check if we're done
        guard self.currentPhotoIndex < fetchedPhotos.count else { return 0 }

        self.logger.debug("Checking to generate new AssetRecords")

        var index = self.currentPhotoIndex
        var processingRecordsCount = 0

        while processingRecordsCount < PhotosBatcher.MAX_UNSYNCED_ASSETS, index < fetchedPhotos.count {
            let currentPhAsset = fetchedPhotos.object(at: index)
            guard fetchedAssetRecords.map[currentPhAsset.localIdentifier] == nil else { index += 1; continue }

            let fileName = await PhotoUtils.getImageURL(asset: currentPhAsset)

            await vc.perform {
                let newAssetRecord = AssetRecord.createNewNonClonedAsset(
                    phAsset: currentPhAsset,
                    descriptor: .photosAsset,
                    originalFileName: fileName?.lastPathComponent ?? currentPhAsset.localIdentifier,
                    vc: vc
                )
                processingRecordsCount += 1
                fetchedAssetRecords.map[currentPhAsset.localIdentifier] = newAssetRecord.objectID
                CoreDataUtils.safeSaveChanges(vc)
            }
            index += 1
        }

        self.logger.debug("Generated \(processingRecordsCount) AssetRecords in this batch")

        self.currentPhotoIndex = index
        return processingRecordsCount
    }

    class AssetRecordMap {
        // Maps "originalIdentifier" to object IDs
        var map: [String: NSManagedObjectID] = [:]
    }
}
