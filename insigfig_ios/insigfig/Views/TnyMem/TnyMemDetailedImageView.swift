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
    @State var isCodableInfoShowing: Bool = false

    var body: some View {
        VStack {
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
        }
        .sheet(isPresented: self.$isCodableInfoShowing) {
            let jsonData = CR_AssetRecord.toCodable(fromRecord: self.viewData.assets[self.imageIndex])?.getPrettyJson() ?? "Could not convert the record into a Codable Record"

            Group {
                ScrollView {
                    ScrollView(.horizontal) {
                        LazyVStack {
                            GroupBox {
                                Text(jsonData)
                                    .fixedSize()
                                    .monospaced()
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Info") {
                    self.isCodableInfoShowing = true
                }
            }
        }.task {
            self.imageData = await self.viewData.loadHighestResImageData(at: self.imageIndex)
            self.didErrorWhileLoading = self.imageData == nil
        }
    }
}
