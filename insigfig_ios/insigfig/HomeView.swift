//
//  HomeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import CoreData
import Foundation
import PopupView
import SwiftUI

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State var isShowingBanenr: Bool = true
    @Binding var signInStatus: SignInStatus

    var body: some View {
        NavigationView {
            VStack {
                Button("Test who ami", action: {
                    self.isShowingBanenr = true
                    Task {
//                        let _ = await Server.sendGetReq(.whoamitest)
                    }
                })

                Text(KratosClient.identity?.id ?? "no identity")

                Text("Sign in status: \(self.signInStatus.rawValue)")
                    .banner(isPresented: $isShowingBanenr, data: BannerData(title: "22Sign in status: \(self.signInStatus.rawValue)", actionTitle: "NICE", level: .warning), action: {
                        print("Clicked")
                    })
            }
        }.popup(isPresented: $isShowingBanenr, position: .bottom, autohideIn: 2.5) {
            Text("Sign in status: \(self.signInStatus.rawValue)")
                .frame(width: 250, height: 60)
                .background(Color(red: 0.85, green: 0.8, blue: 0.95))
                .cornerRadius(10.0)
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(signInStatus: .constant(.offlineOnly))
    }
}
