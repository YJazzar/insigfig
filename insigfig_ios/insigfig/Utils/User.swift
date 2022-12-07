//
//  User.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import Foundation
import SwiftUI

class UserInfo: ObservableObject {
//    @Published var username: String
    @Published var status: SignInStatus {
        didSet {
            print("Changing value")
            self.onStatusChange()
        }
    }

    var onStatusChange: () -> Void

    init() {
        self.status = .autoSignInNotStarted
        self.onStatusChange = {}
    }

    func setOnStatusChange(_ onChange: @escaping () -> Void) {
        self.onStatusChange = onChange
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
