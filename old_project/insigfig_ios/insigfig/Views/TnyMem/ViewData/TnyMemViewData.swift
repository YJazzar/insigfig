//
//  TnyMemViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import CoreData
import Foundation
import Photos
import SwiftUI

/// This class will be used to convert the Core Data model into a format that's easy to display
public class TnyMemViewData: NSObject, NSFetchedResultsControllerDelegate, ObservableObject, Observable {
    private let logger = LoggerFactory("TnyMemViewData")

    @MainActor private let loader: TnyMemPhotoLoader = .init()
    @Published private(set) var syncSummaryInfo: TnyMemViewData.SyncSummaryInfo?
    @Published private(set) var assets: [AssetRecord]
    @Published private(set) var isAuthorizedToReadPhotos: Bool?
    @Published private(set) var photoAuthorizationStatus: PHAuthorizationStatus? {
        didSet {
            self.isAuthorizedToReadPhotos = self.photoAuthorizationStatus == .authorized || self.photoAuthorizationStatus == .limited
        }
    }

    private let viewContext: NSManagedObjectContext
    private var assetRecordsResultsController: NSFetchedResultsController<AssetRecord>? = nil

    private weak var collectionView: UICollectionView?
    private var alreadyScrolledToBottom: Bool = false
    private(set) var imgCellSize: CGSize
//    private(set) var imgResToLoad: CGSize

    override init() {
        // Figure out the size of all images for the collection view
        let side = Int((UIScreen.main.bounds.size.width / 3) - 1.75)
        self.imgCellSize = CGSize(width: side, height: side)
//        self.imgResToLoad = CGSize(width: Int(side * 1.75), height: Int(side * 1.75))
        self.collectionView = nil

        self.viewContext = InSigfigPersistenceController.viewContext
        self.assets = []
        self.syncSummaryInfo = nil

        super.init()

        Task(priority: .userInitiated) { @MainActor in
            await self.checkPhotoAuthorization()

            if self.photoAuthorizationStatus == .authorized {
                self.assetRecordsResultsController = NSFetchedResultsController(
                    fetchRequest: AssetRecord.fetchTnyMemPhotos(),
                    managedObjectContext: self.viewContext,
                    sectionNameKeyPath: nil,
                    cacheName: nil
                )

                self.assetRecordsResultsController?.delegate = self
                try! self.assetRecordsResultsController?.performFetch()
                await self.refresh()
            }
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        Task(priority: .userInitiated) {
            await self.refresh()
        }
    }

    @MainActor public func refresh() async {
        self.assets = self.assetRecordsResultsController?.fetchedObjects ?? []
        self.loader.recomputeCaches(using: self.assets)
        self.collectionView?.reloadData()
        self.refreshSyncSummaryInfo()
    }

    /// Refreshes the counts used in ``TnyMemInfoBanner``
    @MainActor public func refreshSyncSummaryInfo() {
        self.syncSummaryInfo = nil
        // Required to start off in the main queue to make sure we first clear out any stale information
        // then we spin off our own low priority task to recalculate things

        Task(priority: .low) {
            var newInfo = SyncSummaryInfo(
                photosCount: 0,
                videosCount: 0,
                otherAssetTypeCount: 0,
                syncedPhotosCount: 0,
                notSyncedPhotosCount: 0
            )

            for assetRecord in self.assets {
                // Increment the counts broken up by asset type
                if assetRecord.assetType == .image {
                    newInfo.photosCount += 1
                } else if assetRecord.assetType == .video {
                    newInfo.videosCount += 1
                } else {
                    newInfo.otherAssetTypeCount += 1
                }

                // Increment the counts broken up by sync status
                if assetRecord.syncToken?.isTokenOutOfDate() == true {
                    newInfo.notSyncedPhotosCount += 1
                } else {
                    newInfo.syncedPhotosCount += 1
                }
            }

            await MainActor.run {
                self.syncSummaryInfo = newInfo
                self.scrollToBottomIfNeeded()
            }
        }
    }

    public func scrollToBottomIfNeeded() {
        guard self.alreadyScrolledToBottom == false else { return }
        guard let contentHeight = self.collectionView?.contentSize.height else { return }
        guard let screenHeight = self.collectionView?.bounds.size.height else { return }

        let topOfFooter = CGPoint(x: 0, y: contentHeight - screenHeight)
        self.collectionView?.setContentOffset(topOfFooter, animated: false)
        self.alreadyScrolledToBottom = true
    }

    public func setCollectionView(reference collectionView: UICollectionView) {
        self.collectionView = collectionView
    }

    // Called by the UICollectionView whenever a cell is about to be rendered on screen and we need to load a quick image
    @MainActor public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int) {
        let assetRecord = self.assets[index]
        cell.viewData = self
        self.loader.fastLoadImageCellData(for: cell, at: index, with: assetRecord, imgResToLoad: self.imgCellSize)
    }

    // Called by the UICollectionView whenever a cell is about to be rendered on screen and we need to load a quick image
    @MainActor public func loadHighestResImageData(at index: Int) async -> UIImage? {
        // TODO: Does this need to optimized? Not sure how expensive it is to read from CoreData objects like this
        let assetRecord = self.assets[index]

        return await self.loader.loadHighestResImageData(at: index, with: assetRecord)
    }

    @MainActor public func getVideoUrl(for asset: AssetRecord) async -> URL? {
        return await self.loader.getVideoPlayer(for: asset)
    }

    @MainActor public func getAsset(at index: Int) -> AssetRecord? {
        // TODO: Does this need to optimized? Not sure how expensive it is to read from CoreData objects like this
        guard index < self.assets.count else { return nil }
        return self.assets[index]
    }
}

/** Helper functions that can handle requesting user permissions to access device Photos */
extension TnyMemViewData {
    /** Checks if the app already has authorization to access user's photos */
    func checkPhotoAuthorization() async {
        let status = PHPhotoLibrary.authorizationStatus()
        self.logger.info("Checked Photo Library authorization and found: \(status)")

        if status == .notDetermined {
            await self.requestPhotoAuthorization()
        } else {
            await self.setPhotoAuthorizationStatus(status)
        }
    }

    /** Shows the popup to request authorization */
    func requestPhotoAuthorization() async {
        self.logger.info("Requesting authorization from user to read photos")

        let newStatus = await withCheckedContinuation { completion in
            PHPhotoLibrary.requestAuthorization(for: .readWrite, handler: { status in
                completion.resume(returning: status)
            })
        }

        // Set the new status. Make sure .notDetermined isn't set from here
        // (probably not possible for it to come back as .notDetermined if we're requesting permission from the user directly)
        await self.setPhotoAuthorizationStatus(newStatus == .notDetermined ? .denied : newStatus)
    }

    /** Sets the new authorization status (assumes the caller is running in a background thread, and dispatches the update to the main thread) */
    @MainActor func setPhotoAuthorizationStatus(_ newStatus: PHAuthorizationStatus) async {
        self.logger.info("setting new authorization status")
        self.photoAuthorizationStatus = newStatus
    }
}

extension TnyMemViewData {
    struct SyncSummaryInfo {
        // Total counts of things that our app knows about
        public var photosCount: Int
        public var videosCount: Int
        public var otherAssetTypeCount: Int

        // Total counts broken up by sync status
        public var syncedPhotosCount: Int
        public var notSyncedPhotosCount: Int

        public var totalAssets: Int {
            return self.syncedPhotosCount + self.notSyncedPhotosCount
        }
    }
}
