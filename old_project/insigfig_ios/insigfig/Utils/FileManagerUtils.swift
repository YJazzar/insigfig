//
//  FileManagerUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/21/24.
//

import Foundation

class FileManagerUtils {
    // The URL where all AssetRecord data should be saved to
    static var AssetDirectory: URL = {
        var url = try! FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        url = url.appendingPathComponent("Assets", isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path(percentEncoded: true)) {
            try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }()

    /// Figures out what to call a file such that there isn't a file with that name yet
    /// - Parameters:
    ///   - fileName: The idea file name (ex: `"IMG 35420.png"`)
    ///   - directoryURL: The directory we want to save this file into
    /// - Returns: The unique file name we can save into (including the original file extension) (ex:  `"IMG 35420 (2).png"`)
    ///
    /// Example usage:
    ///
    /// ```swift
    /// let fileName = "IMG 23432.png"
    /// let directoryURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    ///
    /// let resolvedFileName = resolveDuplicateFileName(fileName: fileName, inDirectory: directoryURL)
    /// print("Resolved File Name: \(resolvedFileName)")
    /// ```
    ///
    public static func getNewUniqueFileName(fileName: String, inDirectory directoryURL: URL) -> String {
        let fileExtension = (fileName as NSString).pathExtension
        let fileNameWithoutExtension = (fileName as NSString).deletingPathExtension

        let directoryContents = try? FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil, options: [])

        // Check if the original file name doesn't exist
        if !(directoryContents?.contains { $0.lastPathComponent == fileName } ?? false) {
            return fileName
        }

        var resolvedFileName = fileName
        var fileNumber = 1

        while let existingURL = directoryContents?.first(where: { $0.lastPathComponent == resolvedFileName }) {
            // File with the same name already exists
            fileNumber += 1
            resolvedFileName = "\(fileNameWithoutExtension) (\(fileNumber)).\(fileExtension)"
        }

        return resolvedFileName
    }

    public static func deleteOldAssetData(at urlToDelete: URL) -> InSigError? {
        do {
            if FileManager.default.fileExists(atPath: urlToDelete.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: urlToDelete)
            }
            return nil
        } catch {
            return InSigError.create(
                title: "Could not delete a stale asset's data",
                msg: "Why can we not delete it?",
                inner_err: String(describing: error)
            )
        }
    }

    public static func createFileIfNotExists(at fileUrl: URL) {
        if !FileManager.default.fileExists(atPath: fileUrl.path(percentEncoded: false)) {
            FileManager.default.createFile(atPath: fileUrl.path(percentEncoded: false), contents: nil)
        }
    }

//
//    public static func deleteAllClonedAssetData() {
//        do {
//            let assetDirectory = FileManagerUtils.AssetDirectory
//            let allAssetFileURLs = try FileManager.default.contentsOfDirectory(at: assetDirectory,
//                                                                               includingPropertiesForKeys: nil,
//                                                                               options: .skipsHiddenFiles)
//            for singleAssetURL in allAssetFileURLs {
//                // TODO: for some reason the type is .unknown
//                let type = AssetRecordType.getType(fileName: singleAssetURL.absoluteString)
//                guard type == .image || type == .video else { continue }
//                try FileManager.default.removeItem(at: singleAssetURL)
//            }
//        } catch { print(error) }
//    }
}
