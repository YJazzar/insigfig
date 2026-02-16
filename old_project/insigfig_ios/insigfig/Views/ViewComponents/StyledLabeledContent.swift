//
//  StyledLabeledContent.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import SwiftUI

struct StyledLabeledContent<Content: View>: View {
    private var label: String
    private var content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        LabeledContent {
            self.content
        } label: {
            Text(self.label)
                .foregroundStyle(.secondary)
        }
    }
}

// #Preview {
//    StyledLabeledContent()
// }
