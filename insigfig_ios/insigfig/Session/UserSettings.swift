//
//  UserSettings.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/22/23.
//

import Foundation
import SwiftUI

/** Stores all user settings

 Steps when adding a new property:
 1. Add a key to the Keys enum. Don't forget to include it in getKeyPath()
 2. Add the published property to the class, set a default value there
 3. Include the new property in loadSettings()
 */
class UserSettings: ObservableObject {
    // Default values should only apply if the user doesn't already have their defaults saved
    @Published var enableAutoLogin: Bool = true { didSet { self.saveSetting(.enableAutoLogin) }}
    @Published var serverEnvId: Int = EnvironmentManager.getDefaultEnvId() { didSet { self.saveSetting(.serverEnvId) } }

//    @Published var serverEnvId: Int = EnvironmentManager.getDefaultEnvId() {
//        willSet(newServerId) { self.syncContext.trySwitchEnvironment(oldServerId: self.serverEnvId, newServerId: newServerId) }
//        didSet { self.saveSetting(.serverEnvId) }
//    }

    let userDefaults = UserDefaults.standard

    // Key used to indicate if default values have already been saved to the device (ex: first startup)
    let isSavedKey = "isSaved"
    var isLoading = false // Prevents a recursive load/save when reading saved settings

    /** Defines all the 'keys' used to read from NSUserDefaults  */
    public enum Keys: String, CaseIterable {
        case enableAutoLogin
        case serverEnvId

        func getKeyPath() -> PartialKeyPath<UserSettings> {
            switch self {
            case .enableAutoLogin: return \.enableAutoLogin
            case .serverEnvId: return \.serverEnvId
            }
        }
    }

    init(skipLoad skipLoadSettingsFromDevice: Bool = false) {
        // If this is just a temporary instantiation (ex: to lookup what the default setting would be), then no need to load things from the device's settings
        if skipLoadSettingsFromDevice { return }

        // Set the default values if this is the first app startup
        if !self.userDefaults.bool(forKey: self.isSavedKey) {
            self.saveDefaultSettings()
        }

        self.loadSettings()
    }

    /** Loads any settings that're saved onto the device */
    func loadSettings() {
        self.isLoading = true
        self.enableAutoLogin = self.userDefaults.bool(forKey: Keys.enableAutoLogin.rawValue)
        self.serverEnvId = self.userDefaults.integer(forKey: Keys.serverEnvId.rawValue)
        self.isLoading = false
    }

    /** Given that no user defaults are stored on this device, save the default values in */
    func saveDefaultSettings() {
        // Create a new object (to get default values), then iterate over all properties and save them to the user's default
        let newSettings = UserSettings(skipLoad: true)
        for key in Keys.allCases {
            self.userDefaults.set(newSettings[keyPath: key.getKeyPath()], forKey: key.rawValue)
        }

        self.userDefaults.set(true, forKey: self.isSavedKey) // Set the saved flag
        self.loadSettings() // Inefficient to loop again over everything, but it's the easier way
    }

    /** If a user wants to reset the default settings, this function will clear all their old settings */
    func clearUserSettings() {
        self.userDefaults.removeObject(forKey: self.isSavedKey)

        // Clear out all the keys stored
        for key in Keys.allCases {
            self.userDefaults.removeObject(forKey: key.rawValue)
        }

        // Re-initialize all the default settings
        self.saveDefaultSettings()
    }

    /** When a property changes, this function should be called to flush changes to the device
     * - Parameter key: The enum key representing the property that changed
     */
    private func saveSetting(_ key: Keys) {
        if self.isLoading { return }
        self.userDefaults.set(self[keyPath: key.getKeyPath()], forKey: key.rawValue)

        // Note: If you are debugging something around the serverId changing, then note that there is
        // logic handling the actual ServerEnvironment changes in insigfigApp.swift
    }
}
