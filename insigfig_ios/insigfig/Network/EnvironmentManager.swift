//
//  EnvironmentManager.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/24/22.
//

import Foundation
import SwiftUI

enum EnvironmentManagerError: Error {
    /// In case the calling code tries to change to an environment that we don't recognize that ID of
    case invalidEnvironmentID

    /// thrown when we try to change the environment, and try to save stuff to the database, but for some reason fail to sync properly
    case serverSyncFailed
}

class EnvironmentManager: ObservableObject {
    /// The master list of all environments we know of
    public static let EnvList: [ServerEnvironment] = EnvironmentManager.createEnvironmentList()

    /// Keeps track of what environment requests should be made to. We store the ID and object separately because we envID is what gets stored in device's UserPreferences
    @Published private(set) var activeEnvironmentId: ServerEnvironment.EnvironmentId = EnvironmentManager.getDefaultEnvId()
    @Published private(set) var activeEnvironment: ServerEnvironment = EnvironmentManager.EnvList[0]

    public static func isEnvironmentValid(forId id: ServerEnvironment.EnvironmentId) -> Bool {
        return EnvironmentManager.EnvList.contains(where: { $0.EnvironmentId == id })
    }

    /// Looks up the server ID stored in UserDefaults or returns the Test environment
    public static func getDefaultEnvId() -> ServerEnvironment.EnvironmentId {
        var defaultServer = UserDefaults.standard.integer(forKey: UserSettings.Keys.serverEnvId.rawValue)
        if defaultServer == 0 {
            // Hardcoding a `1` for now as the default server ID lol
            UserDefaults.standard.set(1, forKey: UserSettings.Keys.serverEnvId.rawValue)
            defaultServer = 1
        }

        return defaultServer
    }

    // For now, this is where all the known server URLs should be stored
    private static func createEnvironmentList() -> [ServerEnvironment] {
        // NOTE: NEVER use 0 for an environment ID (unless it is the default env). This is because 0 is returned as the
        // default value by UserDefaults.standard.integer() for anything that is not yet set
        return [
            ServerEnvironment(
                EnvironmentId: 1,
                EnvironmentName: "Localhost",
                KratosUrl: "http://127.0.0.1:4433",
                ServerUrl: "http://127.0.0.1:5678"),
            ServerEnvironment(
                EnvironmentId: 2,
                EnvironmentName: "Home DNS (192.168.0.102)",
                KratosUrl: "http://192.168.0.102:4433",
                ServerUrl: "http://192.168.0.102:5678"),
            ServerEnvironment(
                EnvironmentId: 3,
                EnvironmentName: "Main PC (192.168.0.162)",
                KratosUrl: "http://192.168.0.162:4433",
                ServerUrl: "http://192.168.0.162:5678"),
        ]
    }

    /// Will update the static references to `activeEnvironmentId` and `activeEnvironment` using a new environment ID
    /// - Parameter id: The ID of the environment that the device should now reference
    public func switchToEnvironment(usingId id: ServerEnvironment.EnvironmentId) throws {
        guard let chosenEnvironment = EnvironmentManager.EnvList.first(where: { $0.EnvironmentId == id }) else {
            throw EnvironmentManagerError.invalidEnvironmentID
        }

        self.activeEnvironmentId = id
        self.activeEnvironment = chosenEnvironment
    }
}

struct ServerEnvironment: Hashable {
    // NOTE: If this typealias ever changes to a different concrete type, then you must change how
    // the user setting is loaded in UserSettings.loadSettings() (from integer to whatever the new type is)
    public typealias EnvironmentId = Int

    public let EnvironmentId: EnvironmentId
    public let EnvironmentName: String
    public let KratosUrl: String
    public let ServerUrl: String

    init(EnvironmentId: EnvironmentId, EnvironmentName: String, KratosUrl: String, ServerUrl: String) {
        self.EnvironmentId = EnvironmentId
        self.EnvironmentName = EnvironmentName
        self.KratosUrl = KratosUrl
        self.ServerUrl = ServerUrl
    }
}
