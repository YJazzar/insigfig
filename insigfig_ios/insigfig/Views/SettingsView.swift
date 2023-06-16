//
//  Settings.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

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
    @Published var serverEnvID: Int = EnvironmentManager.getDefaultEnvID() { didSet { self.saveSetting(.serverEnvID) }}

    let userDefaults = UserDefaults.standard

    // Key used to inidicate if default values have already been saved to the device (ex: first startup)
    let isSavedKey = "isSaved"
    var isLoading = false // Prevents a recursive load/save when reading saved settings

    /** Defines all the 'keys' used to read from NSUserDefaults  */
    private enum Keys: String, CaseIterable {
        case enableAutoLogin
        case serverEnvID

        func getKeyPath() -> PartialKeyPath<UserSettings> {
            switch self {
            case .enableAutoLogin: return \.enableAutoLogin
            case .serverEnvID: return \.serverEnvID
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
        self.serverEnvID = self.userDefaults.integer(forKey: Keys.serverEnvID.rawValue)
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

     * @param 'key': The enum key representing the property that changed
     */
    private func saveSetting(_ key: Keys) {
        if self.isLoading { return }
        self.userDefaults.set(self[keyPath: key.getKeyPath()], forKey: key.rawValue)
        
        // Note: If you are debugging something around the serverID changing, then note that there is
        // logic handling the actual ServerEnvironment changes in insigfigApp.swift
    }
}

extension UserSettings {}

struct SettingsView: View {
    @State private var alertTitle: String = ""
    @State private var alertMessage: (() -> Text)? = nil
    @State private var showAlert: Bool = false

    @EnvironmentObject var userState: UserInfo
    @EnvironmentObject var userSettings: UserSettings

    var body: some View {
        NavigationView {
            Form {
                Section("App Settings") {
                    Toggle("Enable auto-login", isOn: self.$userSettings.enableAutoLogin)
                }

                Section("Account") {
                    Button(action: self.userSettings.clearUserSettings, label: getText("Reset settings", .orange))
                    Button(action: self.logOut, label: getText("Logout", .red))
                    Button(action: self.logOutAndClearCredentials, label: getText("Logout permanently", .red))
                }

                Section("Environment") {
                    Picker("Environment", selection: self.$userSettings.serverEnvID) {
                        ForEach(EnvironmentManager.EnvList, id: \.EnvironmentID) { env in
                            Text(env.EnvironmentName)
                        }
                    }.pickerStyle(SegmentedPickerStyle())
                }
            }
            .alert(self.alertTitle, isPresented: self.$showAlert, actions: {}, message: self.alertMessage ?? getText(""))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }.navigationViewStyle(StackNavigationViewStyle())
    }

    /** Clears credentials from Keychain then logs out. */
    func logOutAndClearCredentials() {
        print("Clicked")
        if !KeychainManager.clearPassword() {
            self.alertTitle = "Error"
            self.alertMessage = self.getText("Could not delete your password from your Keychain")
            self.showAlert = true
        } else {
            self.userState.status = .notSignedIn // Triggers view re-rendering back to LoginView (look into insigfigApp.swift)
        }
    }

    /** Logs user out */
    func logOut() {
        self.userState.status = .notSignedIn
    }

    /** Creates a Text() View from a string */
    func getText(_ content: String, _ color: Color? = nil) -> () -> Text {
        func generator() -> Text {
            Text(content).foregroundColor(color ?? .primary)
        }
        return generator
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        return SettingsView()
            .environmentObject(UserSettings(skipLoad: true))
    }
}
