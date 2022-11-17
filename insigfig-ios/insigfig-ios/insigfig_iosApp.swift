//
//  insigfig_iosApp.swift
//  insigfig-ios
//
//  Created by Yousuf Jazzar on 11/17/22.
//
//

import SwiftUI

@main
struct insigfig-iosApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
