//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import PopupView
import SwiftUI

@main
struct insigfigApp: App {
    let persistenceController = PersistenceController.shared

    @StateObject private var userState: UserInfo = .init()
    @StateObject private var kratosClient: KratosClient = .init()
    @StateObject private var userSettings: UserSettings = .init()
    @State private var signInStatusToastShowing: Bool = false

    func checkAutoLogin() {
        // Must call it here (cannot call it in init() for some reason)
        self.userState.setOnStatusChange { self.signInStatusToastShowing = true }

        // Only auto-login if autoSignInNotStarted
        if self.userState.status != .autoSignInNotStarted {
            return
        }

//        Test code to auto authenticate after a certain amount of time
//        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
//            self.userState.status = .authenticated
//        }

        // Double check user setting haven't disabled auto-login
        if !self.userSettings.enableAutoLogin {
            self.userState.status = .notSignedIn
            return
        }

        var username = "", password = ""
        _ = KeychainManager.searchCredsInKeyChain(&username, &password)
        if username != "", password != "" {
            self.userState.status = .pendingAutoSignIn

            Task { [username, password] in
                // Start the async authentication
                await self.kratosClient.signIn(username, password)
                if self.kratosClient.session_token != nil {
                    await MainActor.run {
                        self.userState.status = .authenticated
                    }
                } else if self.kratosClient.session_token == nil, self.kratosClient.isServerOffline {
                    await MainActor.run {
                        self.userState.status = .offlineOnly
                    }
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // Show the Home view if a user was found, even if they weren't authenticated
                if self.userState.status == .offlineOnly || self.userState.status == .authenticated || self.userState.status == .pendingAutoSignIn {
                    HomeView()
                        .environment(\.managedObjectContext, persistenceController.container.viewContext)
                }

                // Show the login view if no user is signed in yet
                else {
                    LoginView()
                        .environment(\.managedObjectContext, persistenceController.container.viewContext)
                }
            }
            .environmentObject(self.userState)
            .environmentObject(self.kratosClient)
            .environmentObject(self.userSettings)
            .onAppear(perform: self.checkAutoLogin)
            .popup(isPresented: $signInStatusToastShowing, type: .floater(verticalPadding: 70), position: .bottom, autohideIn: 2) {
                Text(self.userState.status.getText())
//                    .frame(width: 250, height: 20)
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(self.userState.status.getColor())
                    .cornerRadius(20.0)
            }
        }
    }
}
