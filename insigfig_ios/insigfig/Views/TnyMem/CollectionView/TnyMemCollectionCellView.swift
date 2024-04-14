//
//  TnyMemCollectionCellView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import PhotosUI
import SwiftUI

struct InnerCellView: View {
    @ObservedObject public var cellViewData: TnyMemCellViewData
    @EnvironmentObject public var viewData: TnyMemViewData

    var body: some View {
        NavigationLink(
            destination: {
                TnyMemDetailedImageView(cellViewData: self.cellViewData, viewData: self.viewData)
            },
            label: {
                ZStack(alignment: .bottomTrailing) {
                    if let img = self.cellViewData.imageData {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: self.viewData.imgCellSize.width, height: self.viewData.imgCellSize.height)
                            .clipped()
                    } else {
                        ProgressView()
                    }

                    if let token = self.cellViewData.codedAsset?.syncToken {
                        SyncTokenStatusIcon(syncToken: token)
                            .bold()
                            .padding(5)
                            .background {
                                // add a linear gradient. The bottom is black (with 40% transparency) and the top is black (with 100% transparency)
                                LinearGradient(
                                    colors: [SyncTokenStatusIcon.getSyncColor(syncToken: token).opacity(0.3), Color(white: 0, opacity: 0)],
                                    startPoint: .bottomTrailing,
                                    endPoint: .topLeading
                                )
                                .foregroundColor(Color(white: 0.1, opacity: 0.4))
                            }
                    }
                }
            }
        )
        .frame(width: self.viewData.imgCellSize.width, height: self.viewData.imgCellSize.height)
    }
}

public class TnyMemCollectionCellView: UICollectionViewCell, ObservableObject {
    static let ReuseIdentifier: String = "TnyMemCollectionCellView"

    @EnvironmentObject public var viewData: TnyMemViewData

    private var hostedView: UIHostingController<InnerCellView>
    private var cellViewData: TnyMemCellViewData

    override init(frame: CGRect) {
        self.cellViewData = TnyMemCellViewData()
        self.hostedView = UIHostingController(rootView: InnerCellView(cellViewData: self.cellViewData))
        hostedView.view.translatesAutoresizingMaskIntoConstraints = false

        super.init(frame: frame)

        // Position:
        self.contentView.addSubview(hostedView.view)
        NSLayoutConstraint.activate([
            hostedView.view.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            hostedView.view.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            hostedView.view.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            hostedView.view.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
        ])
    }

    func setImageData(from cellData: TnyMemCellViewData, _ targetSize: CGSize) {
        self.cellViewData.copyData(from: cellData)
    }

//    public func setImageRequest(requestId: PHImageRequestID) {
//        self.cellViewData.setImageRequest(requestId: requestId)
//    }

    func animate() {
        UIView.animate(withDuration: 0.75, animations: {
            self.transform = CGAffineTransform(scaleX: 2, y: 2)
        })
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Interface Builder is not supported!")
    }

    @available(*, unavailable)
    override public func awakeFromNib() {
        fatalError("Interface Builder is not supported!")
    }

    override public func prepareForReuse() {
        super.prepareForReuse()
//        self.cellViewData.resetForNewImage()
    }
}

class TnyMemCollectionCellViewVideo: UICollectionViewCell {
    static let ReuseIdentifier: String = "GalleryCellVideo"

    weak var imageView: UIImageView!
    private var index: Int?
    var reqId: PHImageRequestID?

    override init(frame: CGRect) {
        super.init(frame: frame)

        let imageView = UIImageView(frame: .zero)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        self.contentView.addSubview(imageView)

        // Position:
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
        ])

        self.imageView = imageView
    }

    func setImageData(_ index: Int, _ image: UIImage, _ targetSize: CGSize) {
        self.index = index
        self.imageView.image = image.scale(targetSize, .aspectFill)
    }

    func animate() {
        UIView.animate(withDuration: 0.75, animations: {
            self.transform = CGAffineTransform(scaleX: 2, y: 2)
        })
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)

        fatalError("Interface Builder is not supported!")
    }

    override func awakeFromNib() {
        super.awakeFromNib()

        fatalError("Interface Builder is not supported!")
    }

    override func prepareForReuse() {
        super.prepareForReuse()

        if let reqId {
            PHImageManager.default().cancelImageRequest(reqId)
        }

        // Found out that it's less intrusive if we don't clear out the images
        // Clearing them out causes the cell to turn black, which is a little unpleasant when scrolling quickly
//        self.imageView.image = nil
//        self.index = nil
    }
}
