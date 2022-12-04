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

    @Binding var signInStatus: SignInStatus

    @State private var showMenu: Bool = false

    var body: some View {
        let drag = DragGesture().onEnded {
            if $0.translation.width < -100 {
                withAnimation {
                    self.showMenu = false
                }
            }
        }
        NavigationView {
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    VStack {
                        Button("Test who ami", action: {
                            Task {
                                let _ = await Server.sendGetReq(.whoamitest)
                            }
                        })

                        Text(KratosClient.identity?.id ?? "no identity")

                        Text("\(self.signInStatus.rawValue)")

                        Button(action: {
                            print("Open the side menu")
                            withAnimation {
                                self.showMenu = true
                            }
                        }) {
                            Text("Show Menu")
                        }
                    }.frame(width: geometry.size.width, height: geometry.size.height)
                        // .offset(x: self.showMenu ? geometry.size.width / 2 : 0)
                        .opacity(self.showMenu ? 0.5 : 1)
//                        .overlay(self.showMenu ? Rectangle().frame(width: geometry.size.width, height: geometry.size.height).foregroundColor(Color.gray) : nil)
//                        .brightness(self.showMenu ? -0.5 : 0)
                        .disabled(self.showMenu ? true : false)
                    if self.showMenu {
                        MenuView(showMenu: self.$showMenu)
                            .frame(width: geometry.size.width / 2)
                            .transition(.move(edge: .leading))
                    }
                }.frame(width: geometry.size.width, height: geometry.size.height).gesture(drag)

            }.navigationBarTitle("Side Menu", displayMode: .inline)
                .navigationBarItems(leading: (
                    Button(action: {
                        withAnimation {
                            self.showMenu.toggle()
                        }
                    }) {
                        Image(systemName: "line.horizontal.3")
                            .imageScale(.large)
                    }
                ))
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(signInStatus: .constant(.offlineOnly))
    }
}
