//
//  FileManagerUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/21/24.
//

import Foundation

class FileManagerUtils {
    // The URL where all AssetRecord data should be saved to
    static var AssetDirectory: URL? {
        try! FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    }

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
}
