//
//  RecipeViewerStepsSection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/12/23.
//

import SwiftUI

extension RecipeViewer {
    struct StepsSection: View {
        @EnvironmentObject private var recipeRecord: RecipeRecord

        public var section: RecipeSection
        public var showDefaultTitle: Bool

        var body: some View {
            if let title = self.section.title {
                RecipeViewer.SubHeading(title)
            } else if !self.showDefaultTitle {
                RecipeViewer.SubHeading("Instructions")
            }

            let steps = self.section.steps?.array as? [RecipeStep] ?? []

            ForEach(Array(steps.enumerated()), id: \.element.self) { index, step in
                VStack {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(index + 1): ")
                            .foregroundColor(.secondary)
                        Text("\(step.instruction ?? "")")
                    }
                }
            }.padding([.leading], 15)
        }
    }
}
