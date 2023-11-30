//
//  RecipeViewerImageSlider.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/12/23.
//

import SwiftUI

extension RecipeViewer {
    struct ImageSlider: View {
        @EnvironmentObject private var recipeRecord: RecipeRecord
        @Namespace private var animationNamespace
        @State private var isShowingExpandedImage: Bool = false
        @State private var showingExpandedImageIndex: Int = 0

        @Binding public var loadedAssets: [LoadedImageAsset]

        var body: some View {
            if !self.loadedAssets.isEmpty {
                self.ImagesTabView()
                    .presentation(transition: .heroMove, isPresented: self.$isShowingExpandedImage) {
                        ExpandedRecipeImagesView(activeImageIndex: self.showingExpandedImageIndex, assetImages: self.loadedAssets, animationNamespace: self.animationNamespace)
                    }
            }
        }

        @ViewBuilder
        private func ImagesTabView() -> some View {
            let assets = Array(zip(self.loadedAssets.indices, self.loadedAssets))

            TabView {
                ForEach(assets, id: \.0.self) { index, image in
                    Button {
                        withAnimation {
                            self.showingExpandedImageIndex = index
                            self.isShowingExpandedImage = true
                        }
                    } label: {
                        ZStack {
                            Image(uiImage: image.imageData)
                                .resizable()
                                .matchedGeometryEffect(id: image.tnyByteAsset, in: self.animationNamespace)
                                .scaledToFill()
                                .frame(width: UIScreen.main.bounds.size.width, height: 450)
                                .clipped()

                            VStack {
                                Spacer()
                                RecipeViewer.ImageCaption(captionString: image.tnyByteAsset.caption)
                            }
                            .padding([.bottom], 35)
                        }
                    }
                }
            }
            .frame(height: 450)
            .tabViewStyle(PageTabViewStyle())
        }
    }
}

struct ExpandedRecipeImagesView: View {
    @State private var activeImageIndex: Int
    @State private var assetImages: [LoadedImageAsset]

    private var animationNamespace: Namespace.ID

    init(activeImageIndex: Int, assetImages: [LoadedImageAsset], animationNamespace: Namespace.ID) {
        self._activeImageIndex = .init(initialValue: activeImageIndex)
        self._assetImages = .init(initialValue: assetImages)
        self.animationNamespace = animationNamespace
    }

    var body: some View {
        let assets = Array(zip(assetImages.indices, assetImages))

        TabView(selection: self.$activeImageIndex) {
            ForEach(assets, id: \.0.self) { index, image in
                ZStack {
                    ZoomableScrollView {
                        Image(uiImage: image.imageData)
                            .resizable()
                            .matchedGeometryEffect(id: image.tnyByteAsset, in: self.animationNamespace)
                            .scaledToFit()
                    }

                    VStack {
                        Spacer()
                        RecipeViewer.ImageCaption(captionString: image.tnyByteAsset.caption)
                    }
                    .padding([.bottom], 35)
                }.tag(index)
            }
        }
        .tabViewStyle(PageTabViewStyle())
    }
}
