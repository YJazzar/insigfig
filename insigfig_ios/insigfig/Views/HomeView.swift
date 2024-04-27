//
//  HomeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Combine
import CoreData
import Foundation
import PopupView
import SwiftUI

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var inSigSession: InSigSession
    var body: some View {
        SyncStatusBanner(engineStatus: self.inSigSession.syncEngine.engineStatus)
        TabView {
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
//            GalleryView()
//                .tabItem {
//                    Image(systemName: "photo.on.rectangle.angled")
//                    Text("TnyDrm")
//                }
            InSigLogView()
                .tabItem {
                    Image(systemName: "doc.text")
                    Text("Logs")
                }
            TnySyncView()
                .tabItem {
                    Image(systemName: "arrow.triangle.2.circlepath")
                    Text("TnySync")
                }
            SettingsView()
                .tabItem {
                    Image(systemName: "gear")
                    Text("Settings")
                }
        }.task {
            await self.inSigSession.syncEngine.requestUpdatesFromServer(.all)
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
