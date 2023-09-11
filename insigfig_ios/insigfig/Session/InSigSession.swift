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
/// (for example, userSettings depends on syncContext
class InSigSession: ObservableObject {
    @Published public var userState: UserInfo
    @Published public var kratosClient: KratosClient
    @Published public var userSettings: UserSettings
    @Published public var syncContext: SyncContext
    @Published public var inSigAlerts: InSigAlerts

    init() {
        let syncContext = SyncContext()

        self.userState = .init()
        self.kratosClient = .init()
        self.userSettings = .init(syncContext: syncContext)
        self.syncContext = syncContext
        self.inSigAlerts = .init()
    }
}
