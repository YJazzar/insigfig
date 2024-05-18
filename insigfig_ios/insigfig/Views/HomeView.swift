//
//  HomeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Combine
import CoreData
import Foundation
import SwiftUI

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var inSigSession: InSigSession
    var body: some View {
        SyncStatusBanner(engineStatus: self.inSigSession.syncEngine.engineStatus)
        TabView {
            TnyWalletView()
                .tabItem {
                    Image(systemName: "creditcard")
                    Text("Budget")
                }
            TnyByteView()
                .tabItem {
                    Image(systemName: "fork.knife")
                    Text("TnyByte")
                }
            TnyMemView()
                .tabItem {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text("TnyMem")
                }

            SettingsView()
                .tabItem {
                    Image(systemName: "gear")
                    Text("Settings")
                }

        }.task {
//            _ = await self.inSigSession.syncEngine.requestUpdatesFromServer(.all)
//            await self.inSigSession.photosBatcher.startBatching()
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            HomeView()
                .addMockEnvObjects()
        }
    }
}
