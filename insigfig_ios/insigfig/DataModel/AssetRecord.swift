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

    @nonobjc public class func fetchAllStaleAssetsRequest() -> NSFetchRequest<AssetRecord> {
        let request = NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
        request.predicate = NSPredicate(format: "%K == %@ && %K == %@",
                                        #keyPath(AssetRecord.needsUpdateFromServer), NSNumber(booleanLiteral: true),
                                        #keyPath(AssetRecord.isClonedAsset), NSNumber(booleanLiteral: true))
        return request
    }

    @nonobjc public class func fetchClonedAssetsRequest() -> NSFetchRequest<AssetRecord> {
        let request = NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
        request.predicate = NSPredicate(format: "%K == %@", #keyPath(AssetRecord.isClonedAsset), NSNumber(booleanLiteral: true))
        return request
    }

    @NSManaged public var caption: String?
    @NSManaged public var fileName: String?
    @NSManaged public var originalIdentifier: String? // Should be defined if this is a cloned asset
    @NSManaged private(set) var rawType: String?
    @NSManaged private(set) var rawAssetDescriptor: String?
    @NSManaged public var isClonedAsset: Bool
    @NSManaged public var srcServerDeviceId: UUID?
    @NSManaged public var needsUpdateFromServer: Bool
    @NSManaged override public var syncToken: SyncToken?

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
        vc: NSManagedObjectContext
    ) -> AssetRecord {
        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)

        let newAsset = AssetRecord(context: vc)
        newAsset.fileName = ""
        newAsset.isClonedAsset = false
        newAsset.originalIdentifier = phAsset.localIdentifier
        newAsset.srcServerDeviceId = deviceState.serverDeviceId
        newAsset.needsUpdateFromServer = false
        newAsset.assetDescriptor = descriptor
        newAsset.assetType = AssetRecordType.getType(with: phAsset)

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

            let newAsset = AssetRecord(context: vc)
            newAsset.fileName = resolvedFileName
            newAsset.isClonedAsset = true
            newAsset.originalIdentifier = phAsset?.localIdentifier
            newAsset.srcServerDeviceId = deviceState.serverDeviceId
            newAsset.needsUpdateFromServer = false
            newAsset.assetDescriptor = descriptor

            if let phAsset {
                newAsset.assetType = AssetRecordType.getType(with: phAsset)
            } else {
                newAsset.assetType = AssetRecordType.getType(fileName: resolvedFileName)
            }

            return newAsset
        } catch {
            _ = InSigError(
                title: "Failed to save a new AssetRecord",
                msg: "A new asset was being created, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
        AssetRecord.logger.error("Could not create a new AssetRecord.")
        return nil
    }

    func loadAssetData() -> Data? {
        guard self.isClonedAsset else { return nil }

        if self.assetType == .image, let fileName = self.fileName {
            // Get the URL that we need to load from
            let urlToLoad = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)

            guard FileManager.default.fileExists(atPath: urlToLoad.path) else {
                _ = InSigError(
                    title: "Failed to load a AssetRecord because the input URL does not actually exist on the device",
                    msg: "It looks like the image data never actually copied over successfully",
                    inner_err: ""
                )
                return nil
            }

            guard urlToLoad.isFileURL else {
                _ = InSigError(
                    title: "Failed to load a AssetRecord because the input URL was not a file",
                    msg: "For some reason the input URL was a directory, rather than a file",
                    inner_err: ""
                )
                return nil
            }

            // Load the data
            do {
                return try Data(contentsOf: urlToLoad)
            } catch {
                _ = InSigError(
                    title: "Failed to load a AssetRecord",
                    msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                    inner_err: String(describing: error)
                )
            }
        }

        if self.assetType == .video {
            return UIImage(named: "play.circle")?.pngData() ?? nil
        }

        AssetRecord.logger.error("Could not load a AssetRecord's data")
        return nil
    }

    func markAssetAsStale() {
        self.cleanUpClonedAssetData()
        self.needsUpdateFromServer = true
        self.isClonedAsset = true
    }

    /// Clears out the old asset data. Should NOT be called outside of soft-deleting or outside of server syncing
    func cleanUpClonedAssetData() {
        // Make sure the asset hasn't been synced with the server yet
        guard self.isClonedAsset == true else { return }
        guard self.needsUpdateFromServer == false else { return }

        // Get the URL that we need to load from
        guard let fileName = self.fileName else { return }
        let urlToDelete = FileManagerUtils.AssetDirectory.appendingPathComponent(fileName)

        guard FileManager.default.fileExists(atPath: urlToDelete.path) else {
            AssetRecord.logger.warning("Attempted to delete an asset that doesn't actually exist")
            return
        }

        guard urlToDelete.isFileURL else {
            _ = InSigError(
                title: "AssetRecord was somehow trying to delete a director",
                msg: "Uhhh, not sure why this would ever happen. Good luck future usuf...",
                inner_err: ""
            )
            return
        }

        guard FileManager.default.isDeletableFile(atPath: urlToDelete.path) else {
            _ = InSigError(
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
            _ = InSigError(
                title: "Failed to delete an old image references by a AssetRecord",
                msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
    }

    func onDownloadedDataFromServer(_ vc: NSManagedObjectContext, assetData: Data) {
        guard self.isClonedAsset == true else { return }
        guard self.needsUpdateFromServer == true else { return }
        guard let serverSuggestedFileName = self.fileName else { return }

        // Get the URL that we need to load from
        let assetDirectory = FileManagerUtils.AssetDirectory
        let resolvedFileName = FileManagerUtils.getNewUniqueFileName(fileName: serverSuggestedFileName, inDirectory: assetDirectory)
        let resolvedSavePath = assetDirectory.appendingPathComponent(resolvedFileName)

        if FileManager.default.fileExists(atPath: resolvedSavePath.path) {
            _ = InSigError(
                title: "Failed to save a AssetRecord because the destination URL already exists on the device",
                msg: "Maybe the logic to figure out a client file path is broken? This case should have been handled when creating the resolved file name",
                inner_err: ""
            )
            return
        }

        // Save the data to a file, update the asset record
        do {
            try assetData.write(to: resolvedSavePath)
            self.fileName = resolvedFileName
            self.needsUpdateFromServer = false
            self.markRecordAsSynced()
        } catch {
            _ = InSigError(
                title: "Failed to delete an old image references by a AssetRecord",
                msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }

        CoreDataUtils.safeSaveChanges(vc)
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
