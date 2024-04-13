////
////  GalleryCell.swift
////  insigfig
////
////  Created by Yousuf Jazzar on 12/8/22.
////
//
// import PhotosUI
// import SwiftUI
//
// class GalleryCell: UICollectionViewCell {
//    static let ReuseIdentifier: String = "GalleryCell"
//
//    weak var imageView: UIImageView!
//    private var index: Int?
//    var reqId: PHImageRequestID?
//
//    override init(frame: CGRect) {
//        super.init(frame: frame)
//
//        let imageView = UIImageView(frame: .zero)
//        imageView.translatesAutoresizingMaskIntoConstraints = false
//        self.contentView.addSubview(imageView)
//
//        // Position:
//        NSLayoutConstraint.activate([
//            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
//            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
//            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
//            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
//        ])
//
//        self.imageView = imageView
//    }
//
//    func setImageData(_ index: Int, _ image: UIImage, _ targetSize: CGSize) {
//        self.index = index
//        self.imageView.image = image.scale(targetSize, .aspectFill)
//    }
//
//    func animate() {
//        UIView.animate(withDuration: 0.75, animations: {
//            self.transform = CGAffineTransform(scaleX: 2, y: 2)
//        })
//    }
//
//    required init?(coder aDecoder: NSCoder) {
//        super.init(coder: aDecoder)
//
//        fatalError("Interface Builder is not supported!")
//    }
//
//    override func awakeFromNib() {
//        super.awakeFromNib()
//
//        fatalError("Interface Builder is not supported!")
//    }
//
//    override func prepareForReuse() {
//        super.prepareForReuse()
//
//        if let reqId {
//            PHImageManager.default().cancelImageRequest(reqId)
//        }
//
//        // Found out that it's less intrusive if we don't clear out the images
//        // Clearing them out causes the cell to turn black, which is a little unpleasant when scrolling quickly
////        self.imageView.image = nil
////        self.index = nil
//    }
// }
//
// class GalleryCellVideo: UICollectionViewCell {
//    static let ReuseIdentifier: String = "GalleryCellVideo"
//
//    weak var imageView: UIImageView!
//    private var index: Int?
//    var reqId: PHImageRequestID?
//
//    override init(frame: CGRect) {
//        super.init(frame: frame)
//
//        let imageView = UIImageView(frame: .zero)
//        imageView.translatesAutoresizingMaskIntoConstraints = false
//        self.contentView.addSubview(imageView)
//
//        // Position:
//        NSLayoutConstraint.activate([
//            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
//            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
//            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
//            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor)
//        ])
//
//        self.imageView = imageView
//    }
//
//    func setImageData(_ index: Int, _ image: UIImage, _ targetSize: CGSize) {
//        self.index = index
//        self.imageView.image = image.scale(targetSize, .aspectFill)
//    }
//
//    func animate() {
//        UIView.animate(withDuration: 0.75, animations: {
//            self.transform = CGAffineTransform(scaleX: 2, y: 2)
//        })
//    }
//
//    required init?(coder aDecoder: NSCoder) {
//        super.init(coder: aDecoder)
//
//        fatalError("Interface Builder is not supported!")
//    }
//
//    override func awakeFromNib() {
//        super.awakeFromNib()
//
//        fatalError("Interface Builder is not supported!")
//    }
//
//    override func prepareForReuse() {
//        super.prepareForReuse()
//
//        if let reqId {
//            PHImageManager.default().cancelImageRequest(reqId)
//        }
//
//        // Found out that it's less intrusive if we don't clear out the images
//        // Clearing them out causes the cell to turn black, which is a little unpleasant when scrolling quickly
////        self.imageView.image = nil
////        self.index = nil
//    }
// }
