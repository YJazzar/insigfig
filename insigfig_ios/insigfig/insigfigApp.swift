//
//  insigfigApp.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import SwiftUI

@main
struct insigfigApp: App {
    let persistenceController = PersistenceController.shared

    @State private var isSignedIn = false

    var body: some Scene {
        WindowGroup {
            if isSignedIn && KratosClient.session_token != nil {
                HomeView().environment(\.managedObjectContext, persistenceController.container.viewContext)
            }
            else {
                LoginView(isSignedIn: $isSignedIn)
                    .environment(\.managedObjectContext, persistenceController.container.viewContext)
            }
        }
    }
}
