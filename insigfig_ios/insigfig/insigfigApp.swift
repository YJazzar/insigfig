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
    @StateObject private var syncContextInfo: SyncContextInfo = .init(mainObjectContext: PersistenceController.getViewContext())
    @State private var signInStatusToastShowing: Bool = false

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
            .environmentObject(self.syncContextInfo)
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
            .popup(isPresented: self.$userSettings.failedToSwitchServerShowing) {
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
}
