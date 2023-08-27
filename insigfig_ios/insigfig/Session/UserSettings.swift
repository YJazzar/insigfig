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
    // "State" variables related to any fail states involving changing some of these settings
    @Published var failedToSwitchServerShowing: Bool = false
    @Published var isSwitchingEnvironmentInProgress: Bool = false

    // Default values should only apply if the user doesn't already have their defaults saved
    @Published var enableAutoLogin: Bool = true { didSet { self.saveSetting(.enableAutoLogin) }}
    @Published var serverEnvId: Int = EnvironmentManager.getDefaultEnvId() {
        willSet(newServerId) { self.onServerEnvironmentWillChangeTo(newServerId) }
        didSet { self.saveSetting(.serverEnvId) }
    }

    var syncContext: SyncContext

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

    init(syncContext: SyncContext, skipLoad skipLoadSettingsFromDevice: Bool = false) {
        self.syncContext = syncContext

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
        let newSettings = UserSettings(syncContext: self.syncContext, skipLoad: true)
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

    func onServerEnvironmentWillChangeTo(_ newId: Int) {
        // self.userSettings.serverEnvID should not have been mutated yet
        let oldId = self.serverEnvId
        guard newId != oldId else { return }

        // If the environment we're switching to is the same one that's currently active, then there's nothing to do
        guard newId != EnvironmentManager.activeEnvironmentId else { return }

        let context = PersistenceController.getNewBackgroundContext()
        Task {
            self.animateIsSwitchingEnvInProgress(true)
            do {
                // Sync all changes to the server
                try await self.syncContext.PrepareDataForEnvironmentSwitch(backgroundContext: context)

                // For the active environment, make sure we actually change the environment reference in its respective manager
                try EnvironmentManager.switchToEnvironment(usingId: newId)
            } catch {
                // If we failed to make the switch, then just revert back the switch
                self.revertServerUserDefaultAndShowFailure()
                _ = InSigError(
                    title: "Couldn't switch from the environment ID [\(oldId)] to the ID [\(newId)]",
                    msg: "It's possible that the pre-switch sync failed, or we were trying to switch to a non-valid server ID. Check what exception was thrown",
                    inner_err: String(describing: error)
                )
            }
            self.animateIsSwitchingEnvInProgress(false)
        }
    }

    private func revertServerUserDefaultAndShowFailure() {
        Task { @MainActor in
            withAnimation {
                self.serverEnvId = EnvironmentManager.activeEnvironmentId
                self.failedToSwitchServerShowing = true
            }
        }
    }

    private func animateIsSwitchingEnvInProgress(_ newValue: Bool) {
        Task { @MainActor in
            withAnimation { self.isSwitchingEnvironmentInProgress = newValue }
        }
    }
}
