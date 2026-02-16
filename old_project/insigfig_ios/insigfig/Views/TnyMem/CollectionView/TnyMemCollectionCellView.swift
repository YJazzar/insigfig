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
    weak var videoDurationLabelView: UIKitVideoDurationLabel?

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

        // Make the view that should have the video's duration
        let videoDurationLabelView = UIKitVideoDurationLabel(frame: .zero)
        videoDurationLabelView.translatesAutoresizingMaskIntoConstraints = false
        videoDurationLabelView.layoutMargins = UIEdgeInsets(top: 5, left: 5, bottom: 5, right: 5)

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

        self.contentView.addSubview(videoDurationLabelView)
        NSLayoutConstraint.activate([
            videoDurationLabelView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor, constant: -5),
            videoDurationLabelView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor, constant: 5)
        ])

        self.imageView = imageView
        self.syncStatusImageView = syncStatusImageView
        self.videoDurationLabelView = videoDurationLabelView
        self.cellViewData.setHandlers(
            onCellDataUpdated: self.onCellDataUpdated,
            onClearImageData: self.onCellImageDataShouldBeCleared,
            onVideoLengthUpdated: self.onVideoLengthUpdated
        )
    }

    private func onCellDataUpdated() {
        assert(self.viewData != nil, "Need to have self.viewData set before we can render an image")
        self.imageView?.image = self.cellViewData.imageData
        self.syncStatusImageView?.isHidden = false
        self.syncStatusImageView?.setSyncStatus(using: self.cellViewData.assetRecord?.syncToken)
        self.onVideoLengthUpdated()
    }

    private func onCellImageDataShouldBeCleared() {
        self.imageView?.image = nil
        self.syncStatusImageView?.isHidden = true
    }

    private func onVideoLengthUpdated() {
        if let videoDuration = cellViewData.videoDuration {
            self.videoDurationLabelView?.isHidden = false
            self.videoDurationLabelView?.setDuration(videoDuration)
        } else {
            self.videoDurationLabelView?.isHidden = true
        }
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

class UIKitVideoDurationLabel: UIView {
    private weak var videoDurationLabel: UILabel?

    override init(frame: CGRect) {
        // imageView will contain the actual symbol
        let videoDurationLabel = UILabel()
        videoDurationLabel.translatesAutoresizingMaskIntoConstraints = false
        videoDurationLabel.font = UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize)
        videoDurationLabel.textColor = UIColor.white

        super.init(frame: frame)
        self.addSubview(videoDurationLabel)

        NSLayoutConstraint.activate([
            // Center the icon
            videoDurationLabel.topAnchor.constraint(equalTo: self.topAnchor),
            videoDurationLabel.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            videoDurationLabel.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            videoDurationLabel.trailingAnchor.constraint(equalTo: self.trailingAnchor)
        ])

        self.videoDurationLabel = videoDurationLabel
    }

    public func setDuration(_ newDuration: String) {
        self.videoDurationLabel?.text = newDuration
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
}
