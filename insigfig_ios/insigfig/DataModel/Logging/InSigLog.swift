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

public struct InSigLog: Hashable {
    public let level: InSigLogLevel
    public let source: String
    public let msg: String
    public let timestamp: Date = .now
}
