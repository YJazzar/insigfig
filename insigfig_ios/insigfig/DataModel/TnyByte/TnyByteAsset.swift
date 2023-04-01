//
//  TnyByteAsset.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/26/23.
//

import CoreData
import Foundation
import Photos

public extension TnyByteAsset {
    private static let logger = LoggerFactory("TnyByteAsset")

    // The URL where all TnyByeAsset data should be saved to
    internal static var fileManager: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    // converts the raw string to and from the actual enum (raw value is stored in self.raw_level)
    internal var type: TnyByteAssetType {
        get {
            self.willAccessValue(forKey: "rawType")
            let level = self.primitiveValue(forKey: "rawType") as! String?
            self.didAccessValue(forKey: "rawType")
            return TnyByteAssetType(rawValue: level ?? TnyByteAssetType.unknown.rawValue) ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "rawType")
            self.setPrimitiveValue(primitiveValue, forKey: "rawType")
            self.didChangeValue(forKey: "rawType")
        }
    }

    /// Assumes that it's not running on the main thread
    static func createNewAsset(withURL inputFileUrl: URL, vc: NSManagedObjectContext) -> TnyByteAsset? {
        // get the actual filename
        let fileName = DateUtils.filePathFriendlyDate(Date.now) + "-" + inputFileUrl.lastPathComponent

        // Construct the path that we should be saving to
        let outputFileUrl = TnyByteAsset.fileManager?.appendingPathComponent(fileName)
        guard let outputFileUrl else { return nil }

        print("url copying: \(inputFileUrl.absoluteString)")
        print("url saving : \(outputFileUrl.absoluteString)")

        do {
            try? FileManager.default.copyItem(at: inputFileUrl, to: outputFileUrl)

            let newAsset = TnyByteAsset(context: vc)
            newAsset.fileName = fileName
            newAsset.type = .image
            return newAsset
        } catch {
            _ = InSigError(
                title: "Failed to save a new TnyByteAsset",
                msg: "A new asset was being created, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
        TnyByteAsset.logger.error("Could not create a new TnyByteAsset.")
        return nil
    }

    static func getAssetData(asset: TnyByteAsset) -> Data? {
        if asset.type == .image, let fileName = asset.fileName {
            // Get the URL that we need to load from
            let urlToLoad = TnyByteAsset.fileManager?.appendingPathComponent(fileName)
            guard let urlToLoad else {
                _ = InSigError(
                    title: "Failed to load a TnyByteAsset",
                    msg: "For some reason the URL to load was null even though it was expected to not be"
                )
                return nil
            }

            guard FileManager.default.fileExists(atPath: urlToLoad.path) else {
                _ = InSigError(
                    title: "Failed to load a TnyByteAsset because the input URL does not actually exist on the device",
                    msg: "It looks like the image data never actually copied over successfully",
                    inner_err: ""
                )
                return nil
            }

            guard urlToLoad.isFileURL else {
                _ = InSigError(
                    title: "Failed to load a TnyByteAsset because the input URL was not a file",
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
                    title: "Failed to load a TnyByteAsset",
                    msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                    inner_err: String(describing: error)
                )
            }
        }
        TnyByteAsset.logger.error("Could not load a TnyByteAsset's data")
        return nil
    }

    /// Clears out the old asset data
    static func deleteAsset(assetToClear asset: TnyByteAsset) {
        guard let fileName = asset.fileName else { return }

        // Get the URL that we need to load from
        let urlToDelete = TnyByteAsset.fileManager?.appendingPathComponent(fileName)
        guard let urlToDelete else {
            _ = InSigError(
                title: "Failed to delete an old TnyByteAsset",
                msg: "For some reason the URL to load was null even though it was expected to not be.",
                inner_err: "The fileName we were using to construct the full path was: \(fileName)"
            )
            return
        }

        guard FileManager.default.fileExists(atPath: urlToDelete.path) else {
            TnyByteAsset.logger.warning("Attempted to delete an asset that doesn't actually exist")
            return
        }

        guard urlToDelete.isFileURL else {
            _ = InSigError(
                title: "TnyByteAsset was somehow trying to delete a director",
                msg: "Uhhh, not sure why this would ever happen. Good luck future usuf...",
                inner_err: ""
            )
            return
        }

        guard FileManager.default.isDeletableFile(atPath: urlToDelete.path) else {
            _ = InSigError(
                title: "TnyByteAsset couldn't delete the file.",
                msg: "Maybe it's a permissions thing?",
                inner_err: ""
            )
            return
        }

        // delete the file, update the asset record
        do {
            try FileManager.default.removeItem(at: urlToDelete)
            asset.fileName = nil
        } catch {
            _ = InSigError(
                title: "Failed to delete an old image references by a TnyByteAsset",
                msg: "An asset was being loaded, but the changes were not saved properly. Possibly because the urls were not constructed properly, or something was undefined",
                inner_err: String(describing: error)
            )
        }
    }
}

public enum TnyByteAssetType: String {
    case image
    case unknown
}
