//
//  TnyMemDetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import SwiftUI

struct TnyMemDetailedImageView: View {
    public var viewData: TnyMemViewData
    public var imageIndex: Int

    @State var imageData: UIImage? = nil
    @State var didErrorWhileLoading: Bool = false

    var body: some View {
        VStack {
            Text(/*@START_MENU_TOKEN@*/"Hello, World!"/*@END_MENU_TOKEN@*/)
            if let highResImage = self.imageData {
                ZoomableScrollView {
                    Image(uiImage: highResImage)
                        .resizable()
                        .scaledToFit()
                }
            }
            else if self.didErrorWhileLoading {
                Text("Error")
            }
            else {
                ProgressView()
            }
        }.task {
            self.imageData = await self.viewData.loadHighestResImageData(at: self.imageIndex)
            self.didErrorWhileLoading = self.imageData == nil
        }
    }
}
