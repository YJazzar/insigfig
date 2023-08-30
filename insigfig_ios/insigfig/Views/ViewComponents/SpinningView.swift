//
//  SpinningView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//

import SwiftUI

struct SpinningSyncIcon: View {
    @State private var isRotating = 0.0
    @EnvironmentObject var inSigSession: InSigSession

    var body: some View {
        if self.inSigSession.syncContext.isUploadInProgress {
            Image(systemName: "arrow.2.circlepath")
                .rotationEffect(.degrees(isRotating))
                .onAppear {
                    withAnimation(.linear(duration: 1)
                        .speed(1).repeatForever(autoreverses: false)) {
                            isRotating = self.inSigSession.syncContext.isUploadInProgress ? 360.0 : 0
                        }
                }
        } else {
            Image(systemName: "arrow.2.circlepath")
        }
    }
}

struct SpinningSyncIcon_Previews: PreviewProvider {
    static var previews: some View {
        SpinningSyncIcon()
    }
}
