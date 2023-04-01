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
    var type: TnyByteAssetType {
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
}

public enum TnyByteAssetType: String {
    case image
    case unknown
}
