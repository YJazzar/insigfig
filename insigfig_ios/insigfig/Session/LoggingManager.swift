//
//  LoggingManager.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/5/24.
//

import Foundation

class LoggingManager: ObservableObject {
    private(set) var loggedNetworkPackets: [LoggedNetworkPacket]
    private(set) var loggedErrorMessages: [InSigError]
    private(set) var logMessages: [InSigLog]
    
    init() {
        self.loggedNetworkPackets = []
        self.loggedErrorMessages = []
        self.logMessages = []
    }
    
    public func logNetworkPacket(_ newPacketLog: LoggedNetworkPacket) {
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
