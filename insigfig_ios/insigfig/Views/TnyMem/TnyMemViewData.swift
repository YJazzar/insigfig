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

@MainActor private class TnyMemPhotoLoader {
    private var phAssetMap: [String: PHAsset] = [:]
    private var imgLoadOptions: PHImageRequestOptions!

    init() {
        self.imgLoadOptions = TnyMemPhotoLoader.getImageDataRequestOptions()
    }

    public static func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode? = nil) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.isNetworkAccessAllowed = true
        requestOptions.deliveryMode = quality ?? .fastFormat
        return requestOptions
    }

    // Used by the collection view to load the image data
    public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int, with assetRecord: AssetRecord, and identifier: String, imgResToLoad size: CGSize) {
        guard let asset = self.getAssetFromCache(from: identifier) else { return }
        cell.cellViewData.cancelOldRequest()
        cell.cellViewData.index = index

        let reqId = PHImageManager
            .default()
            .requestImage(
                for: asset,
                targetSize: size,
                contentMode: .aspectFill,
                options: self.imgLoadOptions
            ) { img, _ in
                guard let img = img else { return }
                guard index == cell.cellViewData.index else {
                    return
                }
                cell.cellViewData.setNewCellData(index: index, imageData: img, phAsset: asset, assetRecord: assetRecord)
            }

        cell.cellViewData.setReqId(reqId)
    }

    public func getAssetFromCache(from identifier: String) -> PHAsset? {
        if let asset = self.phAssetMap[identifier] {
            return asset
        }

        if let asset = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject {
            self.phAssetMap[identifier] = asset
            return asset
        }

        return nil
    }
}

/// This class will be used to convert the Core Data model into a format that's easy to display
public class TnyMemViewData: NSObject, NSFetchedResultsControllerDelegate, ObservableObject, Observable {
    private let logger = LoggerFactory("TnyMemViewData")

    @Published public var assets: [AssetRecord]
    @Published public var isAuthorizedToReadPhotos: Bool
    @Published public var photoAuthorizationStatus: PHAuthorizationStatus? {
        didSet {
            self.isAuthorizedToReadPhotos = self.photoAuthorizationStatus == .authorized || self.photoAuthorizationStatus == .limited
        }
    }

    private let viewContext: NSManagedObjectContext
    private let assetRecordsResultsController: NSFetchedResultsController<AssetRecord>
//    private var cellViewDataCache: [Int: TnyMemCellViewData]
    private var activeAssetFetchRequests: [PHImageRequestID]

    private weak var collectionView: UICollectionView?
    private(set) var imgCellSize: CGSize
    private(set) var imgResToLoad: CGSize

    @MainActor private let loader: TnyMemPhotoLoader = .init()

    override init() {
        // Figure out the size of all images for the collection view
        let side = (UIScreen.main.bounds.size.width / 3) - 1.75
        self.imgCellSize = CGSize(width: side, height: side)
        self.imgResToLoad = CGSize(width: side * 1.25, height: side * 1.25)
        self.collectionView = nil

        self.viewContext = InSigfigPersistenceController.viewContext
        self.assets = []
//        self.cellViewDataCache = [:]

        self.activeAssetFetchRequests = []
        self.photoAuthorizationStatus = .authorized
        self.isAuthorizedToReadPhotos = true

        self.assetRecordsResultsController = NSFetchedResultsController(
            fetchRequest: AssetRecord.fetchNonClonedAssetsRequest(),
            managedObjectContext: self.viewContext,
            sectionNameKeyPath: nil,
            cacheName: nil
        )

        super.init()

        self.assetRecordsResultsController.delegate = self
        try! self.assetRecordsResultsController.performFetch()

        Task {
            await self.checkPhotoAuthorization()
            await self.refresh()
        }
    }

    public func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        Task {
            await self.refresh()
        }
    }

    @MainActor public func refresh() async {
        self.assets = self.assetRecordsResultsController.fetchedObjects ?? []
        self.collectionView?.reloadData()
    }

    public func setCollectionView(reference collectionView: UICollectionView) {
        self.collectionView = collectionView
    }

    @MainActor public func loadHighestResImageData(for cellData: TnyMemCellViewData) {
//        guard let index = cellData.index else { return }
//        guard let identifier = self.assets[index].originalIdentifier else { return }
//
//        Task {
//            // We use the cached version because that's the more persistent one.
//            // The cellData passed in is really just a temporary class that copies over the object from the cache
//            let cachedCellViewData = self.getCellViewDataFromCache(index: index)
//
//            guard let asset = self.loader.getAssetFromCache(from: identifier) else { return }
//            PHImageManager
//                .default()
//                .requestImage(
//                    for: asset,
//                    targetSize: PHImageManagerMaximumSize,
//                    contentMode: .aspectFit,
//                    options: TnyMemPhotoLoader.getImageDataRequestOptions(.highQualityFormat)
//                ) { img, _ in
//                    guard let img = img else { return }
//                    Task { @MainActor in
//                        cachedCellViewData.highResImageData = img
//                        cellData.copyData(from: cachedCellViewData)
//                    }
//                }
//        }
    }

    @MainActor public func fastLoadImageCellData(for cell: TnyMemCollectionCellView, at index: Int) {
        let assetRecord = self.assets[index]
        guard let identifier = assetRecord.originalIdentifier else { return }

        self.loader.fastLoadImageCellData(for: cell, at: index, with: assetRecord, and: identifier, imgResToLoad: self.imgCellSize)
    }

//    private func getCellViewDataFromCache(index: Int, assetRecord: AssetRecord? = nil) -> TnyMemCellViewData {
    ////        if let cellViewData = self.cellViewDataCache[index] {
    ////            return cellViewData
    ////        } else {
//        let t = assetRecord ?? self.assets[index]
//        assert(t != nil, "Must have an assetRecord when creating a new cellViewData")
//        let cellViewData = TnyMemCellViewData()
//        cellViewData.assetRecord = t
    ////            self.cellViewDataCache[index] = cellViewData
//        return cellViewData
    ////        }
//    }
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
        self.photoAuthorizationStatus = newStatus
    }
}
