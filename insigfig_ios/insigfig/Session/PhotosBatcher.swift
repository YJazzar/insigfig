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
    private var task: Task<Void, Never>? = nil
    private let syncEngine: SyncEngine
    private var currentPhotoIndex: Int = 0

    private static let MAX_UNSYNCED_ASSETS = 100

    var isTaskCancelled: Bool {
        return Task.isCancelled
    }

    var isTaskActive: Bool {
        return self.task != nil
    }

    init(syncEngine: SyncEngine) {
        self.syncEngine = syncEngine
    }

    public func startBatching() async {
        guard self.task == nil || self.task?.isCancelled == true else { return }

        self.task = Task {
            let vc = InSigfigPersistenceController.getNewBackgroundContext()
            var fetchedAssetRecordMap = await self.fetchAssetRecords(vc)
            let fetchedPhotos = self.fetchPhotos()

            while !self.isTaskCancelled {
                // Sync once before just in case there's unsynced data
                let result = await self.syncEngine.sendChangesToServer(.photos)
                guard case .success = result else { return }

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
            var recordMap: AssetRecordMap = .init()

            for assetRecord in allAssets {
                guard let assetRecordIdentifier = assetRecord.originalIdentifier else { continue }
                recordMap.map[assetRecordIdentifier] = assetRecord.objectID
            }

            return recordMap
        }

        return allAssetsMap
    }

    private func fetchPhotos() -> PHFetchResult<PHAsset> {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.predicate = NSPredicate(format: "mediaType = %d || mediaType = %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        return PHAsset.fetchAssets(with: fetchOptions)
    }

    private func generateNextSetOfAssets(
        _ vc: NSManagedObjectContext,
        _ fetchedAssetRecords: AssetRecordMap,
        _ fetchedPhotos: PHFetchResult<PHAsset>
    ) async -> Int {
        // check if we're done
        guard self.currentPhotoIndex < fetchedPhotos.count else { return 0 }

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

        self.currentPhotoIndex = index
        return processingRecordsCount
    }

    class AssetRecordMap {
        // Maps "originalIdentifier" to object IDs
        var map: [String: NSManagedObjectID] = [:]
    }
}
