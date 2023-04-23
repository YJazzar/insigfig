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

    var body: some View {
        TabView {
            TnyByteView()
                .tabItem {
                    Image(systemName: "fork.knife")
                    Text("TnyByte")
                }
            GalleryView()
                .tabItem {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text("TnyDrm")
                }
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
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView()
            .environmentObject(KratosClient()).environmentObject(UserSettings())
            .environmentObject(UserInfo())
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
}
