//
//  TnyMemCollectionCellView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import PhotosUI
import SwiftUI

struct InnerCellView: View {
    @Binding public var imageData: Data?
    @ObservedObject public var viewData: TnyMemViewData

    var body: some View {
        if let data = self.imageData,
           let uiImage = UIImage(data: data)
        {
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            ProgressView()
        }
    }
}

public class TnyMemCollectionCellView: UICollectionViewCell, ObservableObject {
    static let ReuseIdentifier: String = "TnyMemCollectionCellView"

    weak var imageView: UIImageView!
    private var index: Int?
    var reqId: PHImageRequestID?

    @Published public var imageData: Data?

    override init(frame: CGRect) {
        super.init(frame: frame)

        self.imageData = nil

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

    override public func awakeFromNib() {
        super.awakeFromNib()
        fatalError("Interface Builder is not supported!")
    }

    override public func prepareForReuse() {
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
