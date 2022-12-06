//
//  TnyDrmView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import SwiftUI

struct TnyDreamView: View {
    @EnvironmentObject var kratosClient: KratosClient

    var body: some View {
        ZStack(alignment: .leading) {
            VStack {
                Button("Test who ami", action: {
                    Task {
                        let _ = await Server.sendGetReq(.whoamitest)
                    }
                })

                Text(self.kratosClient.identity?.id ?? "no identity")

//                Text("\(self.signInStatus.rawValue)")
            }
        }
    }
}

struct TnyDrmView_Previews: PreviewProvider {
    static var previews: some View {
        TnyDreamView()
    }
}
