//
//  TnyMemCollectionCellView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import PhotosUI
import SwiftUI

public class TnyMemCollectionCellView: UICollectionViewCell {
    static let ReuseIdentifier: String = "TnyMemCollectionCellView"

    public var viewData: TnyMemViewData?
    private(set) var cellViewData: TnyMemCellViewData

    // UI element references
    weak var imageView: UIImageView?
    weak var syncStatusImageView: UIKitSyncTokenStatusIcon?

    override init(frame: CGRect) {
        self.cellViewData = TnyMemCellViewData()

        // Make the main imageView (that actually shows the picture)
        let imageView = UIImageView(frame: .zero)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true

        // Make the imageView containing the sync icon
        let syncStatusImageView = UIKitSyncTokenStatusIcon(frame: .zero)
        syncStatusImageView.translatesAutoresizingMaskIntoConstraints = false
        syncStatusImageView.layoutMargins = UIEdgeInsets(top: 5, left: 5, bottom: 5, right: 5)

        // TODO: If the view doesn't render well, maybe I need to move this to be after adding the subview
        super.init(frame: frame)

        // Position image view and make sure it's added to the view hierarchy
        self.contentView.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
        ])
        self.contentView.addSubview(syncStatusImageView)
        NSLayoutConstraint.activate([
            syncStatusImageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor, constant: -5),
            syncStatusImageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor, constant: -5)
        ])

        self.imageView = imageView
        self.syncStatusImageView = syncStatusImageView
        self.cellViewData.setHandlers(onCellDataUpdated: self.onRefreshCellUI, onClearImageData: self.onCellImageDataShouldBeCleared)
    }

    private func onCellImageDataShouldBeCleared() {
//        guard let viewData = self.viewData else { return }
        self.imageView?.image = nil
        self.syncStatusImageView?.isHidden = true
    }

    private func onRefreshCellUI() {
        assert(self.viewData != nil, "Need to have self.viewData set before we can render an image")
//        guard let viewData = self.viewData else { return }
        self.imageView?.image = self.cellViewData.imageData
        self.syncStatusImageView?.isHidden = false
        self.syncStatusImageView?.setSyncStatus(using: self.cellViewData.assetRecord?.syncToken)
    }

    override public func prepareForReuse() {
        super.prepareForReuse()
        self.cellViewData.cancelOldRequestAndSetIndex(newIndex: self.cellViewData.index)
    }

    // MARK: Useless functions
    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Interface Builder is not supported!")
    }

    @available(*, unavailable)
    override public func awakeFromNib() {
        fatalError("Interface Builder is not supported!")
    }
}

// struct InnerCellView: View {
//    @ObservedObject public var cellViewData: TnyMemCellViewData
//    @EnvironmentObject public var viewData: TnyMemViewData
//
//    @Namespace private var animationNamespace
//
//    var body: some View {
//        NavigationLink(
//            destination: {
//                TnyMemDetailedImageView(cellViewData: self.cellViewData, viewData: self.viewData, animationNamespace: self.animationNamespace)
//            },
//            label: {
////                ZStack(alignment: .bottomTrailing) {
//                if let img = self.cellViewData.imageData {
//                    Image(uiImage: img)
//                        .resizable()
//                        .matchedGeometryEffect(id: self.cellViewData.index, in: self.animationNamespace)
//                        .scaledToFill()
//                        .frame(width: self.viewData.imgCellSize.width, height: self.viewData.imgCellSize.height)
//                        .clipped()
//                } else {
//                    ProgressView()
//                }
//
////                    if let token = self.cellViewData.codedAsset?.syncToken {
////                        Triangle()
////                            .fill(SyncTokenStatusIcon.getSyncColor(syncToken: token))
////                            .frame(width: 25, height: 25)
////                            .opacity(0.9)
////                    }
//
////                    if let token = self.cellViewData.assetRecord?.syncToken {
////                        SyncTokenStatusIcon(syncToken: token)
////                            .contrast(5)
////                            .font(.callout)
////                            .bold()
////                            .padding(5)
////                            .background {
////                                Rectangle()
////                                    .fill(.black)
////                                    .opacity(0.7)
////                                    .cornerRadius(5, corners: .allCorners)
//                ////                                // add a linear gradient. The bottom is black (with 40% transparency) and the top is black (with 100% transparency)
//                ////                                LinearGradient(
//                ////                                    colors: [SyncTokenStatusIcon.getSyncColor(syncToken: token).opacity(0.3), Color(white: 0, opacity: 0)],
//                ////                                    startPoint: .bottomTrailing,
//                ////                                    endPoint: .topLeading
//                ////                                )
//                ////                                .foregroundColor(Color(white: 0.1, opacity: 0.4))
////                            }
////                            .padding(5)
////                    }
////                }
//            }
//        )
////        .frame(width: self.viewData.imgCellSize.width, height: self.viewData.imgCellSize.height)
//    }
// }
