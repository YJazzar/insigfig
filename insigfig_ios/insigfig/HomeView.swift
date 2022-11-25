//
//  HomeView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import CoreData
import Foundation
import SwiftUI

struct HomeView: View {
    @Environment(\.managedObjectContext) private var viewContext

    var body: some View {
        NavigationView {
            Button("Test who ami", action: {
                Task {
                    let data = await Server.sendGetReq(.whoamitest)
                }
            })

            Text(KratosClient.identity?.id ?? "no identity")
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView()
    }
}
