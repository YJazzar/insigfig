//
//  InSigSession.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/22/23.
//

import Foundation
import SwiftUI

/// A wrapper class for all environment objects that a view might need. Keep business logic out of here plz
/// This class makes it easier to manage dependencies for env objects that might depend on each other
/// (for example, `userSettings` depends on `syncContext`)
class InSigSession: ObservableObject {
    @Published public var userState: UserInfo
    @Published public var kratosClient: KratosClient
    @Published public var userSettings: UserSettings
    @Published public var syncContext: SyncContext
    @Published public var inSigOverlays: InSigOverlays
    @Published public var envManager: EnvironmentManager
    @Published public var serverConnection: ServerConnection

    init() {
        let inSigOverlays = InSigOverlays()
        let envManager = EnvironmentManager()
        let kratosClient = KratosClient(envManager: envManager)
        let connection = ServerConnection(envManager, kratosClient)
        let userSettings = UserSettings()
        let userState = UserInfo(kratosClient: kratosClient, userSettings: userSettings, envManager: envManager)
        let syncContext = SyncContext(connection: connection, userState: userState, userSettings: userSettings, inSigOverlays: inSigOverlays, envManager: envManager)

        self.userState = userState
        self.kratosClient = kratosClient
        self.userSettings = userSettings
        self.syncContext = syncContext
        self.inSigOverlays = inSigOverlays
        self.envManager = envManager
        self.serverConnection = connection
    }
}
