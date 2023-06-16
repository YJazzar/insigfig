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
    @StateObject private var userState: UserInfo = .init()
    @StateObject private var kratosClient: KratosClient = .init()
    @StateObject private var userSettings: UserSettings = .init()
    @State private var signInStatusToastShowing: Bool = false
    @State private var failedToSwitchServerShowing: Bool = false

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
            .onReceive(self.userSettings.$serverEnvId, perform: self.onServerEnvironmentChange)
//            .onAppear(perform: self.subscribeToUserStatusChanges)
            // User online connection change toast
            .onReceive(self.userState.$status, perform: { _ in
                self.signInStatusToastShowing = true
            })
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
            // Failed to switch server toast message
            .popup(isPresented: self.$failedToSwitchServerShowing) {
                Text("Failed to switch environments")
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(.red)
                    .cornerRadius(20.0)
            } customize: {
                $0.type(.floater(verticalPadding: 70))
                    .position(.bottom)
                    .autohideIn(4)
            }
        }
    }

    func onServerEnvironmentChange(_ newId: Int) {
        // self.userSettings.serverEnvID contains the old environment's ID.
        let oldId = self.userSettings.serverEnvId
        guard newId != oldId else { return }

        // If the environment we're switching to is the same one that's currently active, then there's nothing to do
        guard newId != EnvironmentManager.activeEnvironmentId else { return }

        let context = PersistenceController.getNewBackgroundContext()
        Task {
            do {
                // Sync all changes to the server
                try await SyncActions.PrepareDataForEnvironmentSwitch(vc: context)

                // For the active environment, make sure we actually change the environment reference in its respective manager
                try EnvironmentManager.switchToEnvironment(usingId: newId)
            } catch {
                // If we failed to make the switch, then just revert back the switch
                self.userSettings.serverEnvId = EnvironmentManager.activeEnvironmentId
                self.failedToSwitchServerShowing = true
                _ = InSigError(
                    title: "Couldn't switch from the environment ID [\(oldId)] to the ID [\(newId)]",
                    msg: "It's possible that the pre-switch sync failed, or we were trying to switch to a non-valid server ID. Check what exception was thrown",
                    inner_err: String(describing: error)
                )
            }
        }
    }
}
