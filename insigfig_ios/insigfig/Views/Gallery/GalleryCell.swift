//
//  GalleryCell.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import PhotosUI
import SwiftUI

class GalleryCell: UICollectionViewCell {
    static let ReuseIdentifier: String = "GalleryCell"

    weak var textLabel: UILabel!
    weak var imageView: UIImageView!

    private var index: Int = -1
    private var image: UIImage?

    override init(frame: CGRect) {
        super.init(frame: frame)

        let textLabel = UILabel(frame: .zero)
        textLabel.translatesAutoresizingMaskIntoConstraints = false
        self.contentView.addSubview(textLabel)

        let imageView = UIImageView(frame: .zero)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        self.contentView.addSubview(imageView)

        // Position:
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor),

            textLabel.topAnchor.constraint(equalTo: self.contentView.topAnchor),
            textLabel.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor),
            textLabel.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            textLabel.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor),
        ])
        self.imageView = imageView
        self.textLabel = textLabel
        self.textLabel.textAlignment = .center

        self.contentView.backgroundColor = .lightGray
    }

    func setImageData(_ index: Int, _ image: UIImage) {
        self.index = index
        self.image = image
        self.imageView.image = image
        self.imageView.tintColor = .red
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

        self.textLabel.text = nil
    }
}
