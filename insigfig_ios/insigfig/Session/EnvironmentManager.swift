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
    public static let EnvList: [ServerEnvironment.EnvironmentId: ServerEnvironment] = EnvironmentManager.createEnvironmentList()

    /// Keeps track of what environment requests should be made to. We store the ID and object separately because we envID is what gets stored in device's UserPreferences
    @Published private(set) var activeEnvironmentId: ServerEnvironment.EnvironmentId
    @Published private(set) var activeEnvironment: ServerEnvironment

    private(set) var canAutoLogin: Bool = UserDefaults.standard.bool(forKey: Keys.canAutoLogin.rawValue) {
        didSet {
            UserDefaults.standard.set(self.canAutoLogin, forKey: Keys.canAutoLogin.rawValue)
        }
    }

    /** Defines all the 'keys' used to read from NSUserDefaults  */
    public enum Keys: String, CaseIterable {
        case serverEnvId
        case canAutoLogin
    }

    public init() {
        let activeEnvId = EnvironmentManager.getDefaultEnvId()
        self.activeEnvironmentId = activeEnvId
        self.activeEnvironment = EnvironmentManager.EnvList[activeEnvId]!

        print("active env")
        print(self.activeEnvironment)
    }

    public static func isEnvironmentValid(forId id: ServerEnvironment.EnvironmentId) -> Bool {
        return EnvironmentManager.EnvList[id] != nil
    }

    /// Looks up the server ID stored in UserDefaults or returns the Test environment
    public static func getDefaultEnvId() -> ServerEnvironment.EnvironmentId {
        var defaultServer = UserDefaults.standard.integer(forKey: Keys.serverEnvId.rawValue)
        if defaultServer == 0 {
            // Hardcoding a `1` for now as the default server ID lol
            UserDefaults.standard.set(1, forKey: Keys.serverEnvId.rawValue)
            defaultServer = 1
        }

        return defaultServer
    }

    // For now, this is where all the known server URLs should be stored
    private static func createEnvironmentList() -> [ServerEnvironment.EnvironmentId: ServerEnvironment] {
        // NOTE: NEVER use 0 for an environment ID (unless it is the default env). This is because 0 is returned as the
        // default value by UserDefaults.standard.integer() for anything that is not yet set
        var serverMap: [ServerEnvironment.EnvironmentId: ServerEnvironment] = [:]

        serverMap[1] = ServerEnvironment(
            environmentId: 1,
            environmentName: "Localhost",
            kratosUrl: "http://127.0.0.1:4433",
            serverUrl: "http://127.0.0.1:5678")

        serverMap[2] = ServerEnvironment(
            environmentId: 2,
            environmentName: "Home DNS (192.168.0.102)",
            kratosUrl: "http://192.168.0.102:4433",
            serverUrl: "http://192.168.0.102:5678")

        serverMap[3] = ServerEnvironment(
            environmentId: 3,
            environmentName: "Main PC (192.168.0.162)",
            kratosUrl: "http://192.168.0.162:4433",
            serverUrl: "http://192.168.0.162:5678")

        serverMap[4] = ServerEnvironment(
            environmentId: 4,
            environmentName: "Actual localhost",
            kratosUrl: "http://localhost:4433",
            serverUrl: "http://localhost:5678")

        return serverMap
    }

    /// Will update the static references to `activeEnvironmentId` and `activeEnvironment` using a new environment ID
    /// - Parameter id: The ID of the environment that the device should now reference
    public func switchToEnvironment(usingId id: ServerEnvironment.EnvironmentId) throws {
        guard id != self.activeEnvironmentId else { return }
        guard let chosenEnvironment = EnvironmentManager.EnvList[id] else {
            throw EnvironmentManagerError.invalidEnvironmentID
        }

        UserDefaults.standard.set(id, forKey: Keys.serverEnvId.rawValue)
        self.canAutoLogin = false

        Task { @MainActor in
            withAnimation {
                self.activeEnvironmentId = id
                self.activeEnvironment = chosenEnvironment
            }
        }
    }

    public func enableAutoLogin() {
        self.canAutoLogin = true
    }
}

struct ServerEnvironment: Hashable {
    // NOTE: If this typealias ever changes to a different concrete type, then you must change how
    // the user setting is loaded in UserSettings.loadSettings() (from integer to whatever the new type is)
    public typealias EnvironmentId = Int

    public let environmentId: EnvironmentId
    public let environmentName: String
    public let kratosUrl: String
    public let serverUrl: String

    init(environmentId: EnvironmentId, environmentName: String, kratosUrl: String, serverUrl: String) {
        self.environmentId = environmentId
        self.environmentName = environmentName
        self.kratosUrl = kratosUrl
        self.serverUrl = serverUrl
    }
}
