//
//  PhotosBatcher.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/29/24.
//

import BackgroundTasks
import CoreData
import Foundation
import Photos

actor PhotosBatcher: ObservableObject {
    private let logger = LoggerFactory("PhotosBatcher")
    private static let MAX_UNSYNCED_ASSETS = 10
    private static let BACKGROUND_TASK_ID = "com.tnymnt.insigfig.PhotosBatcher"

    private var task: Task<Void, Never>? = nil
    private let syncEngine: SyncEngine
    private var currentPhotoIndex: Int = 0

    @MainActor @Published private(set) var isTaskActive: Bool = false

    init(syncEngine: SyncEngine) {
        self.syncEngine = syncEngine
        self.logger.trace("Creating a new instance of PhotosBatcher")

        // e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.tnymnt.insigfig.PhotosBatcher"]
        let registerStatus = BGTaskScheduler.shared.register(forTaskWithIdentifier: PhotosBatcher.BACKGROUND_TASK_ID, using: nil) { _ in
            Task {
                await self.onBackgroundTaskStarting()
            }
//            self.handleAppRefresh(task: task as! BGAppRefreshTask)
        }
        assert(registerStatus == true, "Did I get the task name wrong?")
    }

    public func startBatching() async {
        await self.reevaluateTaskStatus()
        guard await self.isTaskActive == false else { return }

        let request = BGProcessingTaskRequest(identifier: PhotosBatcher.BACKGROUND_TASK_ID)
        request.requiresNetworkConnectivity = true
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("Could not schedule app refresh: \(error)")
        }
    }

    private func onBackgroundTaskStarting() {
        self.task = Task {
            self.logger.trace("Starting to batch create/sync new asset records")

            let vc = InSigfigPersistenceController.getNewBackgroundContext()
            let fetchedAssetRecordMap = await self.fetchAssetRecords(vc)
            let fetchedPhotos = self.fetchPhotos()

            self.logger.info("Total AssetRecords found: \(fetchedAssetRecordMap.map.count)")
            self.logger.info("Total photos found: \(fetchedPhotos.count)")

            await self.reevaluateTaskStatus()
            while await self.isTaskActive {
                self.logger.trace("Attempting to send new AssetRecords to server")

                // Sync once before just in case there's unsynced data
                let syncError = await self.syncEngine.sendChangesToServer(.photos)
                guard syncError == nil else {
                    self.logger.error("Could not continue syncing assets due to an encountered error")
                    return
                }

                let newRecordsGenerated = await self.generateNextSetOfAssets(vc, fetchedAssetRecordMap, fetchedPhotos)
                await self.reevaluateTaskStatus()

                if newRecordsGenerated <= 0 {
                    self.cancelTask()
                    return
                }

                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func reevaluateTaskStatus() async {
        self.logger.trace("Checking if we have a task handle. PhotosBatcher.task = \(String(describing: self.task))")

        var newIsTaskActive: Bool
        if let task = self.task, task.isCancelled == false {
            newIsTaskActive = true
        } else {
            newIsTaskActive = false
        }

        self.logger.trace("Re-Evaluated task status. isTaskActive = \(newIsTaskActive)")

        await MainActor.run { [newIsTaskActive] in
            self.isTaskActive = newIsTaskActive
        }
    }

    public func cancelTask() {
        self.task?.cancel()
        self.task = nil
        Task { @MainActor in await self.reevaluateTaskStatus() }
    }

    private func fetchAssetRecords(_ vc: NSManagedObjectContext) async -> AssetRecordMap {
        let fetchRequest = AssetRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "%K == %@ AND %K == %@",
            #keyPath(AssetRecord.rawAssetDescriptor),
            NSString(string: AssetRecordDescriptor.photosAsset.rawValue),
            #keyPath(AssetRecord.clientProps.isClonedAsset),
            NSNumber(booleanLiteral: false)
        )
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: #keyPath(AssetRecord.assetCreationDate), ascending: true)]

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

        // Counts to keep track
        var index = self.currentPhotoIndex
        var newAssetsToTrack: [(fileName: URL?, phAsset: PHAsset)] = []

        while newAssetsToTrack.count < PhotosBatcher.MAX_UNSYNCED_ASSETS, index < fetchedPhotos.count {
            let currentPhAsset = fetchedPhotos.object(at: index)
            guard fetchedAssetRecords.map[currentPhAsset.localIdentifier] == nil else { index += 1; continue }

            // Append the asset and filename to the list of assets we need to create records for
            let fileName = await PhotoUtils.getImageURL(asset: currentPhAsset)
            newAssetsToTrack.append((fileName, currentPhAsset))

            index += 1
        }

        // Create the new assets in a different loop to avoid spamming CoreData
        await vc.perform {
            for newAsset in newAssetsToTrack {
                let newAssetRecord = AssetRecord.createNewNonClonedAsset(
                    phAsset: newAsset.phAsset,
                    descriptor: .photosAsset,
                    originalFileName: newAsset.fileName?.lastPathComponent ?? newAsset.phAsset.localIdentifier,
                    vc: vc
                )

                // Make sure to track in the map that we've created the record for this asset
                fetchedAssetRecords.map[newAsset.phAsset.localIdentifier] = newAssetRecord.objectID
            }
            CoreDataUtils.safeSaveChanges(vc)
        }

        self.logger.debug("Generated \(newAssetsToTrack.count) AssetRecords in this batch")

        self.currentPhotoIndex = index
        return newAssetsToTrack.count
    }

    class AssetRecordMap {
        // Maps "originalIdentifier" to object IDs
        var map: [String: NSManagedObjectID] = [:]
    }
}
