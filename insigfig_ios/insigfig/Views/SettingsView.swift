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

    @EnvironmentObject var userState: UserInfo

    var body: some View {
        NavigationView {
            Form {
                Section("Keychain") {
                    Button(action: logOutAndClearCredentials, label: getText("Logout and clear Credentials"))
                    Text("\(self.userState.status.rawValue)")
                }
            }
            .alert(self.alertTitle, isPresented: self.$showAlert, actions: {}, message: self.alertMessage ?? getText(""))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    /** Clears credentials from Keychain. */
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

    /** Creates a Text() View from a string */
    func getText(_ content: String) -> () -> Text {
        func generator() -> Text {
            Text(content)
        }
        return generator
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
