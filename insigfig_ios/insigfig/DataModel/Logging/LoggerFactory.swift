//
//  LoggerFactory.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

class LoggerFactory {
    private let source: String
    private static var loggerManager = LoggingManager.getInstance()

    init(_ source: String) {
        self.source = source
    }

    /* Logs an INFO message */
    func info(_ msg: String) {
        self.log(level: .info, msg)
    }

    /* Logs an DEBUG message */
    func debug(_ msg: String) {
        self.log(level: .debug, msg)
    }

    /* Logs an ERROR message */
    func error(_ msg: String) {
        self.log(level: .error, msg)
    }

    /* Logs an WARNING message */
    func warning(_ msg: String) {
        self.log(level: .warning, msg)
    }

    /* Logs an TRACE message */
    func trace(_ msg: String) {
        self.log(level: .trace, msg)
    }

    /* Logs a generic type of message */
    func log(level: InSigLogLevel, _ msg: String, context: NSManagedObjectContext? = nil) {
        print("[\(DateUtils.compactPrintDate(Date.now))] [\(level.rawValue)] [\(self.source)]:: \(msg)")
        LoggerFactory.loggerManager.log(InSigLog(level: level, source: self.source, msg: msg))
    }
}
