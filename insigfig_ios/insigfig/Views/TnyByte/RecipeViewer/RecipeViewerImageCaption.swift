//
//  RecipeViewerImageCaption.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/12/23.
//

import SwiftUI

extension RecipeViewer {
    struct ImageCaption: View {
        public var captionString: String?

        var body: some View {
            if let caption = self.captionString, !caption.isEmpty {
                ZStack {
                    Text(caption)
                        .font(.callout)
                        .padding(6)
                        .foregroundColor(.white)
                }.background(Color.black)
                    .opacity(0.8)
                    .cornerRadius(10.0)
                    .padding(6)
            }
        }
    }
}
