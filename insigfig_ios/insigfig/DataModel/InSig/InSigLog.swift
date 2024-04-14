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
    case warning = "warn"
    case trace
}

extension InSigLog {
    @nonobjc public class func fetchSortedLogs() -> NSFetchRequest<InSigLog> {
        let request = NSFetchRequest<InSigLog>(entityName: "InSigLog")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \InSigLog.timestamp, ascending: true)]
        return request
    }

    // converts the raw string to and from the actual enum (raw value is stored in self.raw_level)
    var level: InSigLogLevel {
        get {
            self.willAccessValue(forKey: "raw_level")
            let level = self.primitiveValue(forKey: "raw_level") as! String?
            self.didAccessValue(forKey: "raw_level")
            return InSigLogLevel(rawValue: level ?? "") ?? .info
        }
        set {
            let primitiveValue = newValue.rawValue
            self.willChangeValue(forKey: "raw_level")
            self.setPrimitiveValue(primitiveValue, forKey: "raw_level")
            self.didChangeValue(forKey: "raw_level")
        }
    }
}
