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
    private let syncEngine: SyncEngine

    private var currentPhotoIndex: Int = 0
    private var processingAssets: [AssetRecord] = []

    var isTaskCancelled: Bool {
        return Task.isCancelled
    }

    init(syncEngine: SyncEngine) {
        self.syncEngine = syncEngine
    }

    func startBatching() async {
        // Sync once before just in case there's unsynced data
        let result = await self.syncEngine.quickSync(.photos)
        guard result else { return }

        let vc =  PersistenceController.getNewBackgroundContext()

        let fetchedAssetRecords = await self.fetchAssetRecords(vc)
        let fetchedPhotos = self.fetchPhotos()
        let maps = self.createMaps(fetchedAssetRecords, fetchedPhotos)

        while !self.isTaskCancelled {
            self.generateNextSetOfAssets(vc, maps.0, fetchedPhotos)
            guard !self.processingAssets.isEmpty else { return }

            let result = await self.syncEngine.quickSync(.photos)
            guard result else { return }
        }
    }

    private func fetchAssetRecords(_ vc: NSManagedObjectContext) async -> [AssetRecord] {
        let fetchRequest = AssetRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "rawAssetDescriptor == %@",
            AssetRecordDescriptor.photosAsset.rawValue
        )

        let allAssets = await vc.perform {
            CoreDataUtils.wrappedFetchRequest(fetchRequest: fetchRequest, vc: vc)
        }

        return allAssets
    }

    private func fetchPhotos() -> PHFetchResult<PHAsset> {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.predicate = NSPredicate(format: "mediaType = %d || mediaType = %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        return PHAsset.fetchAssets(with: fetchOptions)
    }

    private func createMaps(_ fetchedAssetRecords: [AssetRecord], _ fetchedPhotos: PHFetchResult<PHAsset>) -> ([String: AssetRecord], [String: PHAsset]) {
        var recordMap: [String: AssetRecord] = [:]
        var phAssetMap: [String: PHAsset] = [:]

        for assetRecord in fetchedAssetRecords {
            guard let assetRecordIdentifier = assetRecord.originalIdentifier else { continue }
            recordMap[assetRecordIdentifier] = assetRecord
        }

//        for phAssetIndex in 0 ..< (fetchedPhotos.count - 1) {
//            let phAsset = fetchedPhotos.object(at: phAssetIndex)
//            phAssetMap[phAsset.localIdentifier] = phAsset
//        }

        return (recordMap, phAssetMap)
    }

    private func generateNextSetOfAssets(_ vc: NSManagedObjectContext, _ fetchedAssetRecords: [String: AssetRecord], _ fetchedPhotos: PHFetchResult<PHAsset>) {
        // check if we're done
        guard self.currentPhotoIndex >= fetchedPhotos.count else { return }

        let index = self.currentPhotoIndex
        var processingRecords: [AssetRecord] = []

        while processingRecords.count < 10, index >= fetchedPhotos.count {
            let currentPhAsset = fetchedPhotos.object(at: index)
            guard fetchedAssetRecords[currentPhAsset.localIdentifier] == nil else { continue }
            let newAssetRecord = AssetRecord.createNewNonClonedAsset(phAsset: currentPhAsset, descriptor: .photosAsset, vc: vc)
            processingRecords.append(newAssetRecord)
        }

        self.currentPhotoIndex = index
        self.processingAssets = processingRecords
    }
}
