//
//  BorderedCard.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/20/24.
//

import SwiftUI

struct BorderedCard<Content: View>: View {
    private var content: Content

    public var fullWidth: Bool

    init(fullWidth: Bool = false, @ViewBuilder content: () -> Content) {
        self.fullWidth = fullWidth
        self.content = content()
    }

    var body: some View {
        Group {
            if self.fullWidth {
                self.wrappedContent()
                    .frame(maxWidth: .infinity)
            } else {
                self.wrappedContent()
            }
        }
        .padding(7)
        .background(Color(.clear), ignoresSafeAreaEdges: [])
        .foregroundStyle(.blue)
        .background {
            RoundedRectangle(cornerRadius: 15)
                .stroke(.blue, lineWidth: 4)
        }
        // To make sure we don't have a background under the notch
        .background(Color(.clear), ignoresSafeAreaEdges: [])
        // make the background rounded
        .cornerRadius(15)
        .padding(5)
    }

    @ViewBuilder
    private func wrappedContent() -> some View {
        VStack {
            self.content
        }
    }
}

#Preview {
    BorderedCard(fullWidth: true) {
        Text("Tesdt")
        Text("Test")
    }
}
