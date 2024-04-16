//
//  TnyMemDetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import SwiftUI

struct TnyMemDetailedImageView: View {
    @ObservedObject public var cellViewData: TnyMemCellViewData
    @ObservedObject public var viewData: TnyMemViewData

    public var animationNamespace: Namespace.ID

    var body: some View {
        VStack {
            Text(/*@START_MENU_TOKEN@*/"Hello, World!"/*@END_MENU_TOKEN@*/)
            if let highResImage = self.cellViewData.imageData {
                ZoomableScrollView {
                    Image(uiImage: highResImage)
                        .resizable()
                        .matchedGeometryEffect(id: self.cellViewData.index, in: self.animationNamespace)
                        .scaledToFit()
                }
            } else {
                ProgressView()
            }
        }.onAppear {
//            self.viewData.loadHighestResImageData(for: self.cellViewData)
        }
    }
}
