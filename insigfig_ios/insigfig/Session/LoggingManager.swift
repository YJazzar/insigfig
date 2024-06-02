//
//  LoggingManager.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/5/24.
//

import Foundation

class LoggingManager: ObservableObject {
    private static var instance: LoggingManager? = nil

    public static func getInstance() -> LoggingManager {
        if let session = LoggingManager.instance {
            return session
        }

        LoggingManager.instance = .init()
        return LoggingManager.instance!
    }

    private(set) var loggedNetworkPackets: [LoggedNetworkPacket]
    private(set) var loggedErrorMessages: [InSigError]
    private(set) var logMessages: [InSigLog]

    init() {
        assert(LoggingManager.instance == nil, "Cannot redefine the logger if there's already one created")

        self.loggedNetworkPackets = []
        self.loggedErrorMessages = []
        self.logMessages = []

        self.log(
            InSigLog(
                level: .info,
                source: "App",
                msg: "----------------New App Instance-----------------"
            )
        )
    }

    public func logNetworkPacket(_ newPacketLog: LoggedNetworkPacket) {
        if self.loggedNetworkPackets.count > 100 {
            self.loggedNetworkPackets.remove(at: 0)
        }

        self.loggedNetworkPackets.append(newPacketLog)
    }

    public func logError(_ newError: InSigError) {
        self.loggedErrorMessages.append(newError)
    }

    /// For normal log messages (debug, warn, trace,...)
    public func log(_ newLog: InSigLog) {
        self.logMessages.append(newLog)
    }
}
