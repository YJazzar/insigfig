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
/// (for example, `userSettings` depends on `syncEngine`)
class InSigSession: ObservableObject {
    // Things that don't depend on any other objects
    @Published public var inSigOverlays: InSigOverlays
    @Published public var envManager: EnvironmentManager
    @Published public var userSettings: UserSettings
    @Published public var logger: LoggingManager

    // "Meh" dependencies
    @Published public var userState: UserInfo
    @Published public var kratosClient: KratosClient
    @Published public var serverConnection: ServerConnection

    // Objects that depend on pretty much everything above
    @Published public var syncEngine: SyncEngine
    @Published public var photosBatcher: PhotosBatcher

    init() {
        let inSigOverlays = InSigOverlays()
        let envManager = EnvironmentManager()
        let userSettings = UserSettings()
        let loggingManager = LoggingManager.getInstance()
        let kratosClient = KratosClient(envManager: envManager, logger: loggingManager)
        let connection = ServerConnection(envManager, kratosClient, loggingManager)
        let userState = UserInfo(kratosClient: kratosClient, userSettings: userSettings, envManager: envManager)
        let syncEngine = SyncEngine(connection: connection, userState: userState, userSettings: userSettings, inSigOverlays: inSigOverlays, envManager: envManager)
        let photosBatcher = PhotosBatcher(syncEngine: syncEngine)

        self.userState = userState
        self.kratosClient = kratosClient
        self.userSettings = userSettings
        self.syncEngine = syncEngine
        self.photosBatcher = photosBatcher
        self.inSigOverlays = inSigOverlays
        self.envManager = envManager
        self.serverConnection = connection
        self.logger = loggingManager
    }
}
