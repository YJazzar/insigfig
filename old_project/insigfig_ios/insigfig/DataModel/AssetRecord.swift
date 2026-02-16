//
//  AssetRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/26/23.
//

import CoreData
import Foundation
import Photos
import UIKit

@objc(AssetRecord)
public class AssetRecord: SyncableRecord {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<AssetRecord> {
        return NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
    }

    /// Fetch request that gets back all AssetRecords that we need to download from the server
    @nonobjc public class func fetchAllStaleAssetsRequest() -> NSFetchRequest<AssetRecord> {
        let request = NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
        request.predicate = NSPredicate(format: "%K == %@ && %K == %@",
                                        #keyPath(AssetRecord.clientProps.needsUpdateFromServer), NSNumber(booleanLiteral: true),
                                        #keyPath(AssetRecord.clientProps.isClonedAsset), NSNumber(booleanLiteral: true))
        request.sortDescriptors = [NSSortDescriptor(key: #keyPath(AssetRecord.assetCreationDate), ascending: true)]
        return request
    }

    /// Fetch request that gets back all the AssetRecords that might have been downloaded by the server (used for cleaning up old data)
    @nonobjc public class func fetchClonedAssetsRequest() -> NSFetchRequest<AssetRecord> {
        let request = NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
        request.predicate = NSPredicate(format: "%K == %@", #keyPath(AssetRecord.clientProps.isClonedAsset), NSNumber(booleanLiteral: true))
        request.sortDescriptors = [NSSortDescriptor(key: #keyPath(AssetRecord.assetCreationDate), ascending: true)]
        return request
    }

    /// Fetch request that gets back all the photos that should appear in TnyMem
    @nonobjc public class func fetchTnyMemPhotos() -> NSFetchRequest<AssetRecord> {
        let request = NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
        request.predicate = NSPredicate(format: "%K == %@", #keyPath(AssetRecord.rawAssetDescriptor), NSString(string: AssetRecordDescriptor.photosAsset.rawValue))
        request.sortDescriptors = [NSSortDescriptor(key: #keyPath(AssetRecord.assetCreationDate), ascending: true)]
        return request
    }

    @NSManaged public var caption: String?
    @NSManaged public var serverFileName: String?
    @NSManaged public var videoDuration: NSNumber?
    @NSManaged public var assetCreationDate: Date?
    @NSManaged public var assetModificationDate: Date?
    @NSManaged public var originalIdentifier: String? // Should be defined if this is a cloned asset
    @NSManaged private(set) var rawType: String?
    @NSManaged private(set) var rawAssetDescriptor: String?
    @NSManaged public var srcServerDeviceId: UUID?
    @NSManaged override public var syncToken: SyncToken?

    @NSManaged public var clientProps: AssetRecordClientProps?

//    @NSManaged public var fileName: String?
//    @NSManaged public var isClonedAsset: Bool
//    @NSManaged public var needsUpdateFromServer: Bool

    override public func didSave() {}

    override public func onSoftDelete() {
        self.cleanUpClonedAssetData()
    }

    override public func onUndoSoftDelete() {
        self.markAssetAsStale()
    }
}

public extension AssetRecord {
    private static let logger = LoggerFactory("AssetRecord")

    // converts the raw string to and from the actual enum
    internal var assetType: AssetRecordType {
        get {
            self.willAccessValue(forKey: "rawType")
            let level = self.primitiveValue(forKey: "rawType") as! String?
            self.didAccessValue(forKey: "rawType")
            return AssetRecordType(rawValue: level ?? AssetRecordType.unknown.rawValue) ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "rawType")
            self.setPrimitiveValue(primitiveValue, forKey: "rawType")
            self.didChangeValue(forKey: "rawType")
        }
    }

    // converts the raw string to and from the actual enum
    internal var assetDescriptor: AssetRecordDescriptor {
        get {
            self.willAccessValue(forKey: "rawAssetDescriptor")
            let level = self.primitiveValue(forKey: "rawAssetDescriptor") as! String?
            self.didAccessValue(forKey: "rawAssetDescriptor")
            return AssetRecordDescriptor(rawValue: level ?? AssetRecordDescriptor.unknown.rawValue) ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "rawAssetDescriptor")
            self.setPrimitiveValue(primitiveValue, forKey: "rawAssetDescriptor")
            self.didChangeValue(forKey: "rawAssetDescriptor")
        }
    }

    /// Assumes that it's not running on the main thread. Clones the file pointed by `withURL` and saves the new asset
    /// - Parameters:
    ///   - localIdentifier: An identifier that belongs to the PHAsset (if it exists), optional to include
    ///   - descriptor: Gives the server a hint for where this image will be used (also controls directory used to save the image on the server)
    ///   - vc: managed object context
    /// - Returns: The new AssetRecord objects that should be saved
    static func createNewNonClonedAsset(
        phAsset: PHAsset,
        descriptor: AssetRecordDescriptor,
        originalFileName: String,
        vc: NSManagedObjectContext
    ) -> AssetRecord {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)

        let clientProps = AssetRecordClientProps(context: vc)
        clientProps.fileName = originalFileName
        clientProps.needsUpdateFromServer = false
        clientProps.isClonedAsset = false

        let newAsset = AssetRecord(context: vc)
        newAsset.originalIdentifier = phAsset.localIdentifier
        newAsset.srcServerDeviceId = deviceState.serverDeviceId
        newAsset.videoDuration = phAsset.duration as NSNumber
        newAsset.assetCreationDate = phAsset.creationDate
        newAsset.assetModificationDate = phAsset.modificationDate
        newAsset.assetDescriptor = descriptor
        newAsset.assetType = AssetRecordType.getType(with: phAsset)
        newAsset.clientProps = clientProps

        return newAsset
    }

    /// Assumes that it's not running on the main thread. Clones the file pointed by `withURL` and saves the new asset
    /// - Parameters:
    ///   - inputFileUrl: File location of where the original asset exists at (will be copied into our own managed directory of images)
    ///   - localIdentifier: An identifier that belongs to the PHAsset (if it exists), optional to include
    ///   - descriptor: Gives the server a hint for where this image will be used (also controls directory used to save the image on the server)
    ///   - vc: managed object context
    /// - Returns: The new AssetRecord objects that should be saved
    static func createNewAsset(
        withURL inputFileUrl: URL,
        phAsset: PHAsset?,
        descriptor: AssetRecordDescriptor,
        vc: NSManagedObjectContext
    ) -> AssetRecord? {
        let saveDirectory = FileManagerUtils.AssetDirectory

        // Create the filename that we'll use to save a copy of the image
        let resolvedFileName = FileManagerUtils.getNewUniqueFileName(fileName: inputFileUrl.lastPathComponent, inDirectory: saveDirectory)

        // Construct the path that we should be saving to
        let resolvedFileUrl = saveDirectory.appendingPathComponent(resolvedFileName)

        print("url copying: \(inputFileUrl.absoluteString)")
        print("url saving : \(resolvedFileUrl.absoluteString)")

        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)

        do {
            try FileManager.default.copyItem(at: inputFileUrl, to: resolvedFileUrl)

            let clientProps = AssetRecordClientProps(context: vc)
            clientProps.fileName = resolvedFileName
            clientProps.isClonedAsset = true
            clientProps.needsUpdateFromServer = false

            let newAsset = AssetRecord(context: vc)
            newAsset.originalIdentifier = phAsset?.localIdentifier
            newAsset.srcServerDeviceId = deviceState.serverDeviceId
            newAsset.assetDescriptor = descriptor
            newAsset.videoDuration = phAsset?.duration as? NSNumber
            newAsset.assetCreationDate = phAsset?.creationDate ?? Date.now
            newAsset.assetModificationDate = phAsset?.modificationDate ?? Date.now
            newAsset.clientProps = clientProps

            if let phAsset {
                newAsset.assetType = AssetRecordType.getType(with: phAsset)
            } else {
                newAsset.assetType = AssetRecordType.getType(fileName: resolvedFileName)
            }

            return newAsset
        } catch {
            _ = InSigError.create(
                title: "Failed to save a new AssetRecord",
                msg: "A new asset was being created, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
        AssetRecord.logger.error("Could not create a new AssetRecord.")
        return nil
    }

    /// Can be called after downloading an AssetRecord from the server to check if this asset's data
    /// already exists on the device or not
    func assetDataAlreadyExistsOnDevice(deviceServerId: UUID?) -> Bool {
        // Unwrap the identifier
        if let identifier = self.originalIdentifier,
           let deviceServerId,
           // Make sure the source device ID is the current device
           self.srcServerDeviceId == deviceServerId,
           // If we get a PHAsset, then we 100% the original owners of this asset
           let _ = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil).firstObject
        {
            return true
        }

        return false
    }

    func markAssetAsStale() {
        self.cleanUpClonedAssetData()
        self.clientProps?.needsUpdateFromServer = true
        self.clientProps?.isClonedAsset = true
    }

    /// Clears out the old asset data. Should NOT be called outside of soft-deleting or outside of server syncing
    func cleanUpClonedAssetData() {
        // Make sure the asset hasn't been synced with the server yet
        guard self.clientProps?.isClonedAsset == true else { return }
        guard self.clientProps?.needsUpdateFromServer == false else { return }

        // Get the URL that we need to load from
        guard let fileName = self.clientProps?.fileName else { return }
        self.deleteAssetFile(withUrl: FileManagerUtils.AssetDirectory.appendingPathComponent(fileName))
    }

    private func deleteAssetFile(withUrl urlToDelete: URL) {
        guard FileManager.default.fileExists(atPath: urlToDelete.path) else {
            AssetRecord.logger.warning("Attempted to delete an asset that doesn't actually exist")
            return
        }

        guard urlToDelete.isFileURL else {
            _ = InSigError.create(
                title: "AssetRecord was somehow trying to delete a director",
                msg: "Uhhh, not sure why this would ever happen. Good luck future usuf...",
                inner_err: ""
            )
            return
        }

        guard FileManager.default.isDeletableFile(atPath: urlToDelete.path) else {
            _ = InSigError.create(
                title: "AssetRecord couldn't delete the file.",
                msg: "Maybe it's a permissions thing?",
                inner_err: ""
            )
            return
        }

        // delete the file, update the asset record
        do {
            try FileManager.default.removeItem(at: urlToDelete)
        } catch {
            _ = InSigError.create(
                title: "Failed to delete an old image references by a AssetRecord",
                msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
    }

    /// Sets the correct client props to start tracking the asset's file
    /// - Parameter vc: NSManagedObjectContext
    func onPrepareForDownloadFromServer(_ vc: NSManagedObjectContext) -> URL? {
        assert(self.clientProps != nil)
        guard self.clientProps?.isClonedAsset == true else { return nil }
        guard self.clientProps?.needsUpdateFromServer == true else { return nil }
        guard let serverSuggestedFileName = self.serverFileName else { return nil }

        // Allocate a file URL that we can start saving the asset data to
        let assetDirectory = FileManagerUtils.AssetDirectory
        let resolvedFileName = FileManagerUtils.getNewUniqueFileName(fileName: serverSuggestedFileName, inDirectory: assetDirectory)
        let resolvedSavePathForFullResolutionImage = assetDirectory.appendingPathComponent(resolvedFileName)

        // Store the file name in CoreData
        self.clientProps?.fileName = resolvedFileName
        CoreDataUtils.safeSaveChanges(vc)

        // Return the full file URL back to caller to use for streaming data into the file
        return resolvedSavePathForFullResolutionImage
    }

    func onFinishedDownloadingDataFromServer(_ vc: NSManagedObjectContext) {
        assert(self.clientProps != nil)
        guard self.clientProps?.isClonedAsset == true else { return }
        guard self.clientProps?.needsUpdateFromServer == true else { return }

        // Quick sanity check
        assert(self.clientProps?.fileName != nil, "How did we finish downloading to a file if we don't know the fileURL yet?")

        // Update the record to reflect that we have an up-to-date version of the image
        self.clientProps?.needsUpdateFromServer = false
        CoreDataUtils.safeSaveChanges(vc)
    }

    private func saveImageData(toFile savePath: URL, assetData: Data) {
        if FileManager.default.fileExists(atPath: savePath.path) {
            _ = InSigError.create(
                title: "Failed to save a AssetRecord because the destination URL already exists on the device",
                msg: "Maybe the logic to figure out a client file path is broken? This case should have been handled when creating the resolved file name",
                inner_err: ""
            )
            return
        }

        do {
            try assetData.write(to: savePath)
        } catch {
            _ = InSigError.create(
                title: "Failed to delete an old image references by a AssetRecord",
                msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
    }
}

public enum AssetRecordType: String, Codable {
    case image
    case video
    case unknown

    /// This is untested
    static func getType(fileName: String) -> AssetRecordType {
        guard let fileExtension = NSURL(fileURLWithPath: fileName).pathExtension else { return .unknown }
        guard let utt = UTType(filenameExtension: fileExtension) else { return .unknown }

        if utt == .image {
            return .image
        }

        if utt == .video {
            return .video
        }

        return .unknown
    }

    static func getType(with asset: PHAsset) -> AssetRecordType {
        switch asset.mediaType {
        case .image:
            return .image
        case .video:
            return .video
        case .audio:
            return .unknown
        default:
            return .unknown
        }
    }
}

public enum AssetRecordDescriptor: String, Codable {
    case photosAsset
    case recipeAsset
    case unknown
}
