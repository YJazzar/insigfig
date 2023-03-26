//
//  TnyByteAsset.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/26/23.
//

import CoreData
import Foundation
import Photos

extension TnyByteAsset {
    // converts the raw string to and from the actual enum (raw value is stored in self.raw_level)
    var type: PHAssetMediaType {
        get {
            self.willAccessValue(forKey: "rawType")
            let level = self.primitiveValue(forKey: "rawType") as! Int?
            self.didAccessValue(forKey: "rawType")
            return PHAssetMediaType(rawValue: level ?? PHAssetMediaType.unknown.rawValue) ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "rawType")
            self.setPrimitiveValue(primitiveValue, forKey: "rawType")
            self.didChangeValue(forKey: "rawType")
        }
    }

    /// Given a PHAsset, it will copy the underlying data to a new file (managed by the app)
    public func createAsset(vc: NSManagedObjectContext, asset: PHAsset) -> TnyByteAsset {
        let newAsset = TnyByteAsset(context: vc)

        newAsset.type = asset.mediaType
//        asset.

        return newAsset
    }
}

public enum TnyByteAssetType: String {
    case image
    case unknown
}
