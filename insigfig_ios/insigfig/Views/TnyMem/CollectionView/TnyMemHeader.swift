//
//  TnyMemHeader.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/20/24.
//

import Foundation
import SwiftUI
import UIKit

public class TnyMemHeader: UICollectionReusableView {
    static let ReuseIdentifier: String = "TnyMemHeader"
    private var wrappedView: UIHostingController<TnyMemHeader_SwiftUI>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.wrappedView = UIHostingController(rootView: TnyMemHeader_SwiftUI())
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

private struct TnyMemHeader_SwiftUI: View {
    @EnvironmentObject private var inSigSession: InSigSession
    @EnvironmentObject private var viewData: TnyMemViewData

    var body: some View {
        BorderedCard(fullWidth: true) {
            VStack {
                if let summaryData = self.viewData.userSummaryData {
                    Text(self.viewData.debugDescription)
                    Image(systemName: "externaldrive")
                    Text("Total photos: \(summaryData.knownPhotosCount)")
                    Text("Synced photos: \(summaryData.syncedPhotosCount)")
                    Text("UnSynced photos: \(summaryData.notSyncedPhotosCount)")
                } else {
                    HStack {
                        ProgressView()
                        Text("Generating summary...")
                    }
                }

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
        }
    }
}
