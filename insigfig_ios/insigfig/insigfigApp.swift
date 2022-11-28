//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import SwiftUI

enum SignInStatus: String {
    case authenticated // When the app was able to connect to the server and ensure the user's credentials are valid
    case offlineOnly // If credentials were retrieved from Keychain, but the servers were offline
    case notSignedIn // Default state -> no user signed in
    case autoSignInNotStarted // If a username/password pair was found in Keychain, this state will indicate that we still need to make a request to Kratos to confirm if they were the correct credentials
    case pendingAutoSignIn // Comes after autoSignInNotStarted (indicates a request is being sent to Kratos)
}

@main
struct insigfigApp: App {
    let persistenceController = PersistenceController.shared

    @State private var isSignedIn: SignInStatus = .offlineOnly // .autoSignInNotStarted

    func checkAutoLogin() {
        // Only auto-login if we can
        if self.isSignedIn != .autoSignInNotStarted {
            return
        }

        var username = "", password = ""
        _ = KeychainManager.searchCredsInKeyChain(&username, &password)
        if username != "", password != "" {
            self.isSignedIn = .pendingAutoSignIn

            Task { [username, password] in
                // Start the async authentication
                let kc = KratosClient()
                await kc.signIn(username, password)
                if KratosClient.session_token != nil {
                    await MainActor.run {
                        self.isSignedIn = .authenticated
                    }
                } else if KratosClient.session_token == nil, KratosClient.isServerOffline {
                    await MainActor.run {
                        self.isSignedIn = .offlineOnly
                    }
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // Show the Home view if a user was found
                if self.isSignedIn == .offlineOnly || self.isSignedIn == .authenticated || self.isSignedIn == .pendingAutoSignIn {
                    HomeView(signInStatus: $isSignedIn).environment(\.managedObjectContext, persistenceController.container.viewContext)
                }

                // Show the login view if no user is signed in yet
                else {
                    LoginView(isSignedIn: $isSignedIn)
                        .environment(\.managedObjectContext, persistenceController.container.viewContext)
                }
            }.onAppear(perform: self.checkAutoLogin)
        }
    }
}
