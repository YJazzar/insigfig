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

//    @Binding var signInStatus: SignInStatus

    var body: some View {
        TabView {
            GalleryView()
                .tabItem {
                    Image(systemName: "person.2.crop.square.stack")
                    Text("Gallery")
                }
            InSigErrorView()
                .tabItem {
                    Image(systemName: "doc.text")
                    Text("Gallery")
                }
            TnyDreamView()
                .tabItem {
                    Image(systemName: "photo.on.rectangle.angled")
                    Text("TnyDream")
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
    }
}
