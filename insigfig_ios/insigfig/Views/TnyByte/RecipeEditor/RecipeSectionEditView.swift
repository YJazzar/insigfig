//
//  RecipeEditSectionView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import SwiftUI

struct RecipeSectionEditView: View {
    @Environment(\.managedObjectContext) private var viewContext

    public var sectionIndex: Int
    @ObservedObject public var section: RecipeReflection.SectionReflection
    @Binding public var recipeErrors: RecipeValidationError

    var body: some View {
        Section {
            List {
                let zippedSteps = zip(self.section.steps, self.$section.steps)
                ForEach(Array(zippedSteps), id: \.0.stableId) { _, step in
                    ExpandableTextEditor(content: step.instruction, placeholder: "Next step...")
                }
                .onDelete(perform: self.deleteLine)
                .onMove(perform: self.moveLines)
                .id(self.section.steps.count)

                self.addStepButton()
            }
        } header: {
            TextField("Title", text: self.$section.title)
        } footer: {
            if let errorString = self.recipeErrors.sectionErrors[sectionIndex]?.joined(separator: ", ") {
                Text(errorString)
                    .foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private func addStepButton() -> some View {
        Button {
            withAnimation {
                self.section.steps.append(RecipeReflection.StepReflection(instruction: ""))
            }
        } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                    .foregroundColor(.green)
                Text("Add")
            }
        }
    }

    private func deleteLine(offsets: IndexSet) {
        withAnimation {
            var newSteps: [RecipeReflection.StepReflection] = []
            let oldSteps = self.section.steps
            for (index, step) in oldSteps.enumerated() {
                if !offsets.contains(index) {
                    newSteps.append(step)
                }
            }
            self.section.steps = newSteps
        }
    }

    private func moveLines(fromOffsets: IndexSet, toOffset: Int) {
        withAnimation {
            self.section.steps.move(fromOffsets: fromOffsets, toOffset: toOffset)
        }
    }
}
