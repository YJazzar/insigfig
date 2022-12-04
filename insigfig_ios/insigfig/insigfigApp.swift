//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import PopupView
import SwiftUI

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
        }
    }
}

@main
struct insigfigApp: App {
    let persistenceController = PersistenceController.shared

    @State private var signInStatusToastShowing: Bool = false
    @State private var isSignedIn: SignInStatus = .offlineOnly { // .autoSignInNotStarted {
        didSet {
            self.signInStatusToastShowing = true
        }
    }

    func checkAutoLogin() {
        // Only auto-login if we can
        if self.isSignedIn != .autoSignInNotStarted {
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            self.isSignedIn = .authenticated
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
                .popup(isPresented: $signInStatusToastShowing, type: .toast, position: .bottom, autohideIn: 2) {
                    Text(self.isSignedIn.getText())
                        .frame(width: 400, height: 40)
                        .padding(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 0))
                        .background(self.isSignedIn.getColor())
                        .cornerRadius(10.0)
                }
        }
    }
}
