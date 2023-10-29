//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import PopupView
import SwiftUI

struct AppRoot: View {
    @EnvironmentObject var userState: UserInfo

    var body: some View {
        // Show the Home view if a user was found, even if they weren't authenticated
        if self.userState.status == .offlineOnly || self.userState.status == .authenticated || self.userState.status == .pendingAutoSignIn {
            HomeView()
        }

        // Show the login view if no user is signed in yet
        else {
            LoginView()
        }
    }
}

@main
struct InsigfigApp: App {
    @StateObject private var inSigSession: InSigSession = .init()

    var body: some Scene {
        WindowGroup {
            AppRoot()
                .addInSigAlertsView()
                .environment(\.managedObjectContext, PersistenceController.getViewContext())
                .environmentObject(self.inSigSession)
                .environmentObject(self.inSigSession.userState)
                .environmentObject(self.inSigSession.userSettings)
                .environmentObject(self.inSigSession.syncContext)
                .environmentObject(self.inSigSession.kratosClient)
                .environmentObject(self.inSigSession.serverConnection)
                .environmentObject(self.inSigSession.envManager)
                .environmentObject(self.inSigSession.inSigAlerts)
                // User online connection change toast
                .onReceive(self.inSigSession.userState.$status, perform: { _ in
//                self.signInStatusToastShowing = true
                    self.inSigSession.inSigAlerts.signInStatusToast.isVisible = true
                })
        }
    }
}
