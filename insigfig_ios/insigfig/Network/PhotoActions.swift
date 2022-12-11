//
//  PhotoActions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/9/22.
//

import Foundation
import MobileCoreServices
import PhotosUI
import UniformTypeIdentifiers

class PhotoActions {
    static func sendImage(asset: PHAsset, image: UIImage, metaData: [String: Any], imageUrl: URL?) async {
//        print("New version '\(UTType.heic.identifier)'")
//        print("Olf version '\(kUTTypeImage)'")

//        let utiTypes: [UTType?] = [UTType.image, .movie, .video, .mp3, .audio, .quickTimeMovie, .mpeg, .mpeg2Video, .mpeg2TransportStream, .mpeg4Movie, .mpeg4Audio, .appleProtectedMPEG4Audio, .appleProtectedMPEG4Video, .avi, .aiff, .wav, .midi, .livePhoto, .tiff, .gif, .png, .heic, .heif, UTType("com.apple.quicktime-image"), .icns, .fileURL, .rawImage, .aliasFile, .rawImage, .data, .appleArchive, .appleProtectedMPEG4Audio, .appleProtectedMPEG4Video, .appleScript, .application, .applicationBundle, .aiff, .applicationExtension, .arReferenceObject, .assemblyLanguageSource, .audiovisualContent, .avi, .bmp, .bundle, .bz2, .item, .livePhoto, .propertyList, .text]
//
//        utiTypes.forEach { type in
//            image.loadData(withTypeIdentifier: type!.identifier, forItemProviderCompletionHandler: {
//                data, _ in
//
//                if data == nil {
//                    print("Skipping \(type?.identifier) - \(type?.description)")
//                    return
//                }
//                print("FOUNDDDD:  \(type?.identifier) - \(type?.description)")
        ////                Task {
        ////                    print("Data: ", data)
        ////                    let result = await Server.sendPostReq(.uploadImage, body: data)
        ////                    print("Checking any errs: ", err)
        ////                }
//            })
//        }

//        // image.pngData()
//        image.loadData(withTypeIdentifier: UTType.image.identifier, forItemProviderCompletionHandler: {
//            data, err in
//            Task {
//                print("Data: ", data)
//                let result = await Server.sendPostReq(.uploadImage, body: data)
//                print("Checking any errs: ", err)
//            }
//        })

        let imageData = image.pngData()

        var headers: [String: String] = [:]
        if let date = asset.creationDate?.ISO8601Format() {
            headers["creation_date"] = date
        }
        if let date = asset.modificationDate?.ISO8601Format() {
            headers["modification_date"] = date
        }

//        let temp = try? JSONSerialization.data(withJSONObject: metaData)
        headers["metadata"] = "{}" // String(decoding: temp!, as: Unicode.UTF8.self)

        headers["suggested_name"] = imageUrl!.lastPathComponent

        let newData = try? Data(contentsOf: imageUrl!)
        let result = await Server.sendPostReq(.uploadImage, headers: headers, body: newData)
        print("Response from image upload: ")
        print(result)

//        let jsonData = try? JSONSerialization.data(withJSONObject: metaData)
//        let result = await Server.sendPostReq(.uploadImage, body: jsonData)
//        print("Response: ")
//        print(result)
    }
}
