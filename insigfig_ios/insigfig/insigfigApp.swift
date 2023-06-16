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
//    @StateObject private var persistenceController = PersistenceController.shared
    @StateObject private var userState: UserInfo = .init()
    @StateObject private var kratosClient: KratosClient = .init()
    @StateObject private var userSettings: UserSettings = .init()
    @State private var signInStatusToastShowing: Bool = false

    func subscribeToUserStatusChanges() {
        // Must call it here (cannot call it in init() for some reason)
        self.userState.setOnStatusChange { self.signInStatusToastShowing = true }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                // Show the Home view if a user was found, even if they weren't authenticated
                if self.userState.status == .offlineOnly || self.userState.status == .authenticated || self.userState.status == .pendingAutoSignIn {
                    HomeView()
                }

                // Show the login view if no user is signed in yet
                else {
                    LoginView()
                }
            }
            .environment(\.managedObjectContext, PersistenceController.getViewContext())
            .environmentObject(self.userState)
            .environmentObject(self.kratosClient)
            .environmentObject(self.userSettings)
            .onReceive(self.userSettings.$serverEnvID, perform: self.onServerEnvironmentChange)
            .onAppear(perform: self.subscribeToUserStatusChanges)
            .popup(isPresented: self.$signInStatusToastShowing) {
                Text(self.userState.status.getText())
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(self.userState.status.getColor())
                    .cornerRadius(20.0)
            } customize: {
                $0.type(.floater(verticalPadding: 70))
                    .position(.bottom)
                    .autohideIn(2)
            }
        }
    }

    func onServerEnvironmentChange(_ newID: Int) {
        // self.userSettings.serverEnvID contains the old ID
        print("new ID : \(newID)")
        print("old ID : \(self.userSettings.serverEnvID)")
        print()
        let context = PersistenceController.getNewBackgroundContext()
        Task {
            guard await SyncActions.PrepareDataForEnvironmentSwitch(vc: context) else {
                // TODO: reset the server user settings (might need to do it manually
                return
            }

            // For the active environment, make sure we actually change the environment reference in its respective manager
            try? EnvironmentManager.switchToEnvironment(usingID: newID)
        }
    }
}
