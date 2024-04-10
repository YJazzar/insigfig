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

    /* Logs a generic type of message */
    func log(level: InSigLogLevel, _ msg: String, context: NSManagedObjectContext? = nil) {
//        // Create the entity
//        let vc = context ?? PersistenceController.getViewContext()
//        let newLog = InSigLog(context: vc)
//        newLog.source = self.source
//        newLog.level = level
//        newLog.timestamp = Date.now
//        newLog.msg = msg
//
//        print("ysj[\(DateUtils.compactPrintDate(newLog.timestamp!))] [\(newLog.level.rawValue)] [\(newLog.source ?? "")]:: \(newLog.msg ?? "")")
//
//        do {
//            if vc.hasChanges {
//                try vc.save()
//            }
//        } catch {
//            _ = InSigError.create(
//                title: "Couldn't save InSigLog entities using core data",
//                msg: "The log object that we couldn't save: \(newLog). \nCheck inner error for more info",
//                inner_err: String(describing: error)
//            )
//        }
    }
}
