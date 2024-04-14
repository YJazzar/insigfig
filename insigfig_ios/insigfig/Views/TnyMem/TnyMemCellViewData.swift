//
//  TnyMemCellViewData.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import Foundation
import Photos
import UIKit

public class TnyMemCellViewData: ObservableObject {
    @Published public var index: Int?
    @Published public var imageData: UIImage?
    var isHighQualityImageLoaded: Bool?
    var phAsset: PHAsset?
    var codedAsset: AssetRecord?

    public func setImage(index: Int, image: UIImage) {
        self.index = index
        self.imageData = image
    }

    public func copyData(from cellData: TnyMemCellViewData) {
        self.resetForNewImage()

        self.index = cellData.index
        self.imageData = cellData.imageData
        self.isHighQualityImageLoaded = cellData.isHighQualityImageLoaded
        self.phAsset = cellData.phAsset
        self.codedAsset = cellData.codedAsset
    }

    private func resetForNewImage() {
        self.imageData = nil
        self.index = nil
    }
}
