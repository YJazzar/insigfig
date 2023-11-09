//
//  User.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import Foundation
import SwiftUI

class UserInfo: ObservableObject {
    @Published private(set) var status: SignInStatus = .autoSignInNotStarted {
        didSet {
            if self.status == .notSignedIn {
                self.onLogout()
            }

            if self.status == .authenticated {
                self.envManager.enableAutoLogin()
            }
        }
    }

    let kratosClient: KratosClient
    let userSettings: UserSettings
    let envManager: EnvironmentManager

    init(kratosClient: KratosClient, userSettings: UserSettings, envManager: EnvironmentManager) {
        self.kratosClient = kratosClient
        self.userSettings = userSettings
        self.envManager = envManager
        self.status = .autoSignInNotStarted
    }

    func getSavedUserCredentials() -> (String, String) {
        var username = ""
        var password = ""
        _ = KeychainManager.searchCredsInKeyChain(forEnv: self.envManager.activeEnvironment, &username, &password)
        return (username, password)
    }

    func startAutoLogin(username: String, password: String) {
        // Only auto-login if autoSignInNotStarted and is allowed
        guard self.status == .autoSignInNotStarted else { return }
        guard self.envManager.canAutoLogin else { return }

        // Double check user setting haven't disabled auto-login
        guard self.userSettings.enableAutoLogin else {
            self.status = .autoSignInDisabled
            return
        }

        self.recheckLoginStatus(credentials: (username, password))
    }

    func recheckLoginStatus(credentials: (String, String)? = nil) {
        let (username, password) = credentials ?? self.getSavedUserCredentials()

        if username != "", password != "" {
            self.status = .pendingAutoSignIn

            Task { [username, password] in
                // Start the async authentication
                await self.kratosClient.signIn(username, password)
                if self.kratosClient.session_token != nil {
                    await MainActor.run {
                        self.status = .authenticated
                    }
                } else if self.kratosClient.session_token == nil, self.kratosClient.isServerOffline {
                    await MainActor.run {
                        self.status = .offlineOnly
                    }
                } else { // Assume something went wrong with signing in
                    await MainActor.run {
                        self.status = .notSignedIn
                    }
                }
            }
        }
    }

    @MainActor func setStatus(to newStatus: SignInStatus) {
        self.status = newStatus
    }

    private func onLogout() {
        self.kratosClient.signOut()
        self.userSettings.enableAutoLogin = false
    }
}

enum SignInStatus: String {
    // When the app was able to connect to the server and ensure the user's credentials are valid
    case authenticated

    // If credentials were retrieved from Keychain, but the servers were offline
    case offlineOnly

    // Default state -> no user signed in
    case notSignedIn

    // If a username/password pair was found in Keychain, this state will indicate that we still need to make a request to Kratos to confirm if they were the correct credentials
    case autoSignInNotStarted

    // Comes after autoSignInNotStarted (indicates a request is being sent to Kratos)
    case pendingAutoSignIn

    case autoSignInDisabled // If autoSignIn was disabled in the device's settings

    func getText() -> String {
        switch self {
        case .authenticated:
            return "Successfully Authenticated!"
        case .offlineOnly:
            return "In offline mode"
        case .notSignedIn:
            return "Not signed in"
        case .autoSignInNotStarted:
            return "Auto sign in not started"
        case .pendingAutoSignIn:
            return "Attempting auto-login"
        case .autoSignInDisabled:
            return "Auto sign in not enabled"
        }
    }

    func getColor() -> Color {
        switch self {
        case .authenticated:
            return .green
        case .offlineOnly:
            return .gray
        case .notSignedIn:
            return .red
        case .autoSignInNotStarted:
            return .blue
        case .pendingAutoSignIn:
            return .blue
        case .autoSignInDisabled:
            return .yellow
        }
    }
}
