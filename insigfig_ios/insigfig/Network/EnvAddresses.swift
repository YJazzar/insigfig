//
//  Addresses.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/24/22.
//

import Foundation

// class EnvAddresses {
// Running emulator:
//    public static let KratosUrl: String = "http://127.0.0.1:4433"
//    public static let ServerUrl: String = "http://127.0.0.1:5678"

// On actual device
//    public static let KratosUrl: String =
//    public static let ServerUrl: String =
// }

enum EnvironmentManagerError: Error {
    case invalidEnvironmentID
}

enum EnvironmentManager {
    public static let EnvList: [ServerEnvironment] = EnvironmentManager.createEnvironmentList()
    private(set) static var activeEnvironmentID: ServerEnvironment.EnvironmentID = EnvironmentManager.getDefaultEnvID()
    private(set) static var activeEnvironment: ServerEnvironment = EnvironmentManager.EnvList[0]

    /// Given an environment ID, the environment reference stored in the EnvironmentManager singleton will be swapped
    public static func switchToEnvironment(usingID id: ServerEnvironment.EnvironmentID) throws {
        guard let chosenEnvironment = EnvironmentManager.EnvList.first(where: { $0.EnvironmentID == id }) else {
            throw EnvironmentManagerError.invalidEnvironmentID
        }

        self.activeEnvironmentID = id
        self.activeEnvironment = chosenEnvironment
    }

    public static func getDefaultEnvID() -> ServerEnvironment.EnvironmentID {
        return 1 // hardcoded for now lol
    }

    // For now, this is where all the known server URLs should be stored
    private static func createEnvironmentList() -> [ServerEnvironment] {
        return [
            ServerEnvironment(
                EnvironmentID: 1,
                EnvironmentName: "Test",
                KratosUrl: "http://192.168.0.102:4433",
                ServerUrl: "http://192.168.0.102:5678"),
            ServerEnvironment(
                EnvironmentID: 2,
                EnvironmentName: "Production",
                KratosUrl: "http://192.168.0.102:4433",
                ServerUrl: "http://192.168.0.102:5678")
        ]
    }
}

struct ServerEnvironment: Hashable {
    // NOTE: If this typealias ever changes to a different concrete type, then you must change how
    // the user setting is loaded in UserSettings.loadSettings() (from integer to whatever the new type is)
    public typealias EnvironmentID = Int

    public let EnvironmentID: EnvironmentID
    public let EnvironmentName: String
    public let KratosUrl: String
    public let ServerUrl: String

    init(EnvironmentID: EnvironmentID, EnvironmentName: String, KratosUrl: String, ServerUrl: String) {
        self.EnvironmentID = EnvironmentID
        self.EnvironmentName = EnvironmentName
        self.KratosUrl = KratosUrl
        self.ServerUrl = ServerUrl
    }
}
