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
    // The URL where all AssetRecord data should be saved to
    internal static var fileManager: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    @nonobjc public class func fetchRequest() -> NSFetchRequest<AssetRecord> {
        return NSFetchRequest<AssetRecord>(entityName: "AssetRecord")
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
        // todo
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
        // Create the filename that we'll use to save a copy of the image
        let clonedFileName = DateUtils.filePathFriendlyDate(Date.now) + "-" + inputFileUrl.lastPathComponent

        // Construct the path that we should be saving to
        let clonedFileUrl = AssetRecord.fileManager?.appendingPathComponent(clonedFileName)
        guard let clonedFileUrl else { return nil }

        print("url copying: \(inputFileUrl.absoluteString)")
        print("url saving : \(clonedFileUrl.absoluteString)")

        let deviceState = DeviceSyncState.getOrCreateDeviceState(vc: vc)

        do {
            try FileManager.default.copyItem(at: inputFileUrl, to: clonedFileUrl)

            let newAsset = AssetRecord(context: vc)
            newAsset.fileName = clonedFileName
            newAsset.isClonedAsset = true
            newAsset.originalIdentifier = phAsset?.localIdentifier
            newAsset.srcServerDeviceId = deviceState.serverDeviceId
            newAsset.needsUpdateFromServer = false
            newAsset.assetDescriptor = descriptor

            if let phAsset {
                newAsset.assetType = AssetRecordType.getType(with: phAsset)
            } else {
                newAsset.assetType = AssetRecordType.getType(fileName: clonedFileName)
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
        if self.assetType == .image, let fileName = self.fileName {
            // Get the URL that we need to load from
            guard let urlToLoad = AssetRecord.fileManager?.appendingPathComponent(fileName) else { return nil }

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

    /// Clears out the old asset data. Should NOT be called outside of soft-deleting or outside of server syncing
    func cleanUpClonedAssetData() {
        // Get the URL that we need to load from
        guard let fileName = self.fileName else { return }
        guard let urlToDelete = AssetRecord.fileManager?.appendingPathComponent(fileName) else { return }

        // Make sure the asset hasn't been synced with the server yet
        guard self.isClonedAsset == true else { return }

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
            self.fileName = nil
        } catch {
            _ = InSigError(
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
    case recipeAsset
    case unknown
}
