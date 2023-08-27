//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import PopupView
import SwiftUI

struct TestView: View {
    @EnvironmentObject var userState: UserInfo

    var body: some View {
        // Show the Home view if a user was found, even if they weren't authenticated
//                let status =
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
struct insigfigApp: App {
    @State private var signInStatusToastShowing: Bool = false
    @StateObject private var inSigSession: InSigSession = .init()

    var body: some Scene {
        WindowGroup {
            Group {
                TestView()
            }
            .environment(\.managedObjectContext, PersistenceController.getViewContext())
            .environmentObject(self.inSigSession)
            .environmentObject(self.inSigSession.userState)
            .environmentObject(self.inSigSession.userState)
            .environmentObject(self.inSigSession.syncContext)
            .environmentObject(self.inSigSession.kratosClient)
            // User online connection change toast
            .onReceive(self.inSigSession.userState.$status, perform: { _ in
                self.signInStatusToastShowing = true
            })
            .popup(isPresented: self.$signInStatusToastShowing) {
                Text(self.inSigSession.userState.status.getText())
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(self.inSigSession.userState.status.getColor())
                    .cornerRadius(20.0)
            } customize: {
                $0.type(.floater(verticalPadding: 70))
                    .position(.bottom)
                    .autohideIn(2)
            }
            // Failed to switch server toast message
            .popup(isPresented: self.$inSigSession.userSettings.failedToSwitchServerShowing) {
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
