//
//  Settings.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import SwiftUI

struct SettingsView: View {
    @State private var alertTitle: String = ""
    @State private var alertMessage: (() -> Text)? = nil
    @State private var showAlert: Bool = false

    @EnvironmentObject var inSigSession: InSigSession

    var body: some View {
        NavigationView {
            Form {
                Section("App Settings") {
                    Toggle("Enable auto-login", isOn: self.$inSigSession.userSettings.enableAutoLogin)
                }

                Section("Account") {
                    Button(action: self.inSigSession.userSettings.clearUserSettings, label: getText("Reset settings", .orange))
                    Button(action: self.logOut, label: getText("Logout", .red))
                    Button(action: self.logOutAndClearCredentials, label: getText("Logout permanently", .red))
                }

                EnvironmentPickerView(userSettings: self.inSigSession.userSettings)
            }
            .alert(self.alertTitle, isPresented: self.$showAlert, actions: {}, message: self.alertMessage ?? getText(""))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .viewLoadingShield(isLoading: self.$inSigSession.userSettings.isSwitchingEnvironmentInProgress)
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
            self.inSigSession.userState.status = .notSignedIn // Triggers view re-rendering back to LoginView (look into insigfigApp.swift)
        }
    }

    /** Logs user out */
    func logOut() {
        self.inSigSession.userState.status = .notSignedIn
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
            .environmentObject(InSigSession())
//            .environment(\.inSigSession, .init())
//            .environmentObject(UserSettings(skipLoad: true))
    }
}
