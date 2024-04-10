//
//  SyncStatusBanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/7/24.
//

import SwiftUI

struct SyncStatusBanner: View {
//    @EnvironmentObject var inSigSession: InSigSession
    @ObservedObject var engineStatus: SyncEngineStatus

    var body: some View {
        if self.engineStatus.networkActivity != .idle {
            self.BannerCard()
        }
    }

    @ViewBuilder
    private func BannerCard() -> some View {
        VStack {
            if let completed = self.engineStatus.completedPendingRecords,
               let totalRecords = self.engineStatus.totalPendingRecords,
               totalRecords > 0
            {
                ProgressView(value: Double(completed), total: Double(totalRecords)) {
                    self.statusTitle()
                } currentValueLabel: {
                    Text("\(completed) / \(totalRecords)")
                        .foregroundStyle(.gray)
                }
            } else {
                HStack {
                    self.statusTitle()
                        .padding(5)
                    ProgressView()
                }
            }
        }
        .padding(7)
        .background(Color(.clear), ignoresSafeAreaEdges: [])
        .foregroundStyle(.blue)
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .stroke(.blue, lineWidth: 5)
        }
        // To make sure we don't have a background under the notch
        .background(Color(.clear), ignoresSafeAreaEdges: [])
        // make the background rounded
        .cornerRadius(15)
        .padding(5)
        .shadow(color: .gray, radius: 5)
    }

    @ViewBuilder
    private func statusTitle() -> some View {
        if self.engineStatus.networkActivity == .inProgressDownload {
            Text("Download in progress")
        } else if self.engineStatus.networkActivity == .inProgressUpload {
            Text("Upload in progress")
        }
    }
}

#Preview {
    let status: SyncEngineStatus = .init()
    Task {
        await status.setNetworkStatus(.inProgressUpload)
        await status.updatePendingRecordCount(completed: 35, total: 100)
    }
    return SyncStatusBanner(engineStatus: status)
}
