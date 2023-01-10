//
//  LoggerFactory.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import Foundation

class LoggerFactory {
    private static let persistenceContext = PersistenceController.shared.container.viewContext
    private let source: String

    init(_ source: String) {
        self.source = source
    }

    func info(_ msg: String) {
        self.log(level: .info, msg)
    }

    func debug(_ msg: String) {
        self.log(level: .debug, msg)
    }

    func error(_ msg: String) {
        self.log(level: .error, msg)
    }

    func warning(_ msg: String) {
        self.log(level: .warning, msg)
    }

    func log(level: InSigLogLevel, _ msg: String) {
        // Create the entity
        let newLog = InSigLog(context: LoggerFactory.persistenceContext)
        newLog.source = self.source
        newLog.level = level
        newLog.timestamp = Date.now
        newLog.msg = msg

        do {
            if LoggerFactory.persistenceContext.hasChanges {
                try LoggerFactory.persistenceContext.save()
            }
        }
        catch {
            _ = InSigError(
                title: "Couldn't save InSigLog entities using core data",
                msg: "Check inner error for more info",
                inner_err: String(describing: error)
            )
        }
    }
}
