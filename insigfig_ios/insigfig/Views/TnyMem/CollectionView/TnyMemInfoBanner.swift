//
//  TnyMemInfoBanner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/20/24.
//

import Foundation
import SwiftUI
import UIKit

// A "footer" cell view used in the UICollectionView to show information about the sync status of the device
public class TnyMemInfoBanner: UICollectionReusableView {
    static let ReuseIdentifier: String = "TnyMemHeader"
    private var wrappedView: UIHostingController<TnyMemInfoBanner_SwiftUI>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.wrappedView = UIHostingController(rootView: TnyMemInfoBanner_SwiftUI())
        self.wrappedView?.sizingOptions = .intrinsicContentSize
        self.addSubview(self.wrappedView!.view)

        self.wrappedView!.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            self.wrappedView!.view.topAnchor.constraint(equalTo: self.topAnchor),
            self.wrappedView!.view.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.wrappedView!.view.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.wrappedView!.view.trailingAnchor.constraint(equalTo: self.trailingAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override public func preferredLayoutAttributesFitting(_ layoutAttributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        // Use this view to calculate the optimal size based on the collection view's width
        let targetSize = self.wrappedView!.view.systemLayoutSizeFitting(CGSize(width: UIView.layoutFittingExpandedSize.width, height: UIView.layoutFittingExpandedSize.height),
                                                                        withHorizontalFittingPriority: .required, // Width is fixed
                                                                        verticalFittingPriority: .fittingSizeLevel) // Height can be as large as needed

        let modifiedAttributes = super.preferredLayoutAttributesFitting(layoutAttributes)
        modifiedAttributes.frame.size = targetSize
        return modifiedAttributes
    }
}

// SwiftUI view because I'm too dumb to figure out UIKit
private struct TnyMemInfoBanner_SwiftUI: View {
    @EnvironmentObject private var inSigSession: InSigSession
    @EnvironmentObject private var viewData: TnyMemViewData

    var body: some View {
        VStack {
            if let summaryData = self.viewData.syncSummaryInfo {
                self.MainBannerInfo(summaryData)
            } else {
                HStack {
                    ProgressView()
                    Text("Generating summary...")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(10)
    }

    @ViewBuilder
    private func MainBannerInfo(_ syncSummaryInfo: TnyMemViewData.SyncSummaryInfo) -> some View {
        // The summary line showing all the counts broken up by asset type
        self.AssetTypeSummaryLine(syncSummaryInfo)

        // A progress view of how much still needs to be synced
        self.AssetSyncProgressView(syncSummaryInfo)

        Group {
            if self.inSigSession.photosBatcher.isTaskActive {
                Button("Cancel sync") {
                    Task {
                        await self.inSigSession.photosBatcher.cancelTask()
                    }
                }
            } else {
                Button("Start sync") {
                    Task {
                        await self.inSigSession.photosBatcher.startBatching()
                    }
                }
            }
        }
        .buttonStyle(BorderedButtonStyle())
    }

    private func AssetTypeSummaryLine(_ syncSummaryInfo: TnyMemViewData.SyncSummaryInfo) -> some View {
        var stringifiedCounts: [String] = []

        if syncSummaryInfo.photosCount > 0 {
            stringifiedCounts.append("\(syncSummaryInfo.photosCount) Photos")
        }

        if syncSummaryInfo.videosCount > 0 {
            stringifiedCounts.append("\(syncSummaryInfo.videosCount) Videos")
        }

        if syncSummaryInfo.otherAssetTypeCount > 0 {
            stringifiedCounts.append("\(syncSummaryInfo.otherAssetTypeCount) Items")
        }

        return Text(stringifiedCounts.joined(separator: ", "))
    }

    @ViewBuilder
    private func AssetSyncProgressView(_ syncSummaryInfo: TnyMemViewData.SyncSummaryInfo) -> some View {
        if syncSummaryInfo.notSyncedPhotosCount > 0 {
            ProgressView(value: Double(syncSummaryInfo.syncedPhotosCount), total: Double(syncSummaryInfo.totalAssets)) {
                EmptyView()
            } currentValueLabel: {
                Text("\(syncSummaryInfo.syncedPhotosCount) / \(syncSummaryInfo.totalAssets)")
                    .foregroundStyle(.gray)
            }
        } else {
            EmptyView()
        }
    }
}
