//
//  InSigLog.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

public enum InSigLogLevel: String, Codable {
    case info
    case debug
    case error
    case warning
    case unknown
}

extension InSigLog {
    public enum CodingKeys: String, CodingKey {
        case level = "raw_level"
        case msg
        case source
        case timestamp
    }

    // converts the raw string to and from the actual enum (raw value is stored in self.raw_level)
    var level: InSigLogLevel {
        get {
            self.willAccessValue(forKey: "raw_level")
            let level = self.primitiveValue(forKey: "raw_level") as! String?
            self.didAccessValue(forKey: "raw_level")
            return InSigLogLevel(rawValue: level ?? "") ?? .unknown
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "raw_level")
            self.setPrimitiveValue(primitiveValue, forKey: "raw_level")
            self.didChangeValue(forKey: "raw_level")
        }
    }
}
