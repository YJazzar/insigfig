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

    override init(frame: CGRect) {
        self.cellViewData = TnyMemCellViewData()

        let imageView = UIImageView(frame: .zero)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        super.init(frame: frame) // TODO: If the view doesn't render well, maybe I need to move this to be after adding the subview

        
        // Position image view and make sure it's added to the view hierarchy
        self.contentView.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
        ])

        self.imageView = imageView
        self.cellViewData.setOnUpdateHandler(onCellDataUpdated: self.onRefreshCellUI)
    }

    private func onRefreshCellUI() {
        assert(self.viewData != nil, "Need to have self.viewData set before we can render an image")

        guard let viewData = self.viewData else { return }
        self.imageView?.image = self.cellViewData.imageData // self.cellViewData.imageData?.scale(viewData.imgCellSize, .aspectFill)
    }

    override public func prepareForReuse() {
        super.prepareForReuse()
        self.cellViewData.cancelOldRequestAndSetIndex(newIndex: nil)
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
