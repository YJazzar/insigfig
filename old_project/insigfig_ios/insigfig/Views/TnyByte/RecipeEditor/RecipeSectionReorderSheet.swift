//
//  RecipeSectionReorderSheet.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import SwiftUI

struct RecipeSectionReorderSheet: View {
    @EnvironmentObject private var recipeReflection: RecipeReflection

    /// Must have an InSigOverlay object be local to this view since this is hosted inside of it's own Sheet (otherwise, the app-wide
    /// version of this object will take over and try to show the confirmation dialog while the sheet is still open, which results in a crash
    /// In general, any alerts/confirmation dialogs that appear over sheets must be added by the sheet itself (or a component inside of it)
    @StateObject private var scopedInSigOverlays: InSigOverlays = .init()

    @Binding public var showSectionReorderSheet: Bool
    public var moveSection: (_ fromOffsets: IndexSet, _ toOffset: Int) -> Void
    public var deleteSections: (_ sectionsToDelete: IndexSet) -> Void

    var body: some View {
        NavigationView {
            VStack(alignment: .leading) {
                List {
                    Section {
                        ForEach(self.recipeReflection.sections, id: \.stableId) { section in
                            Text(section.title)
                        }
                        .onMove(perform: self.moveSection)
                        .onDelete(perform: self.onDelete)
                        .environment(\.editMode, .constant(EditMode.active))
                        .id("SectionContainer")
                    } header: {
                        Text("Drag and drop to re-order sections")
                            .textCase(nil) // Otherwise the title will be all caps
                    }
                }
            }
            .addInSigAlertsView()
            .environmentObject(self.scopedInSigOverlays)
            .navigationBarItems(trailing:
                Button("Done", action: {
                    self.showSectionReorderSheet = false
                })
            )
            .navigationBarTitle("Edit Sections", displayMode: .inline)
        }
    }

    private func onDelete(_ sectionsToDelete: IndexSet) {
        Task {
            let result = await self.scopedInSigOverlays.showAlert(using: InSigAlerts.SectionConfirmDelete())
            if result == .continueAction {
                withAnimation {
                    self.deleteSections(sectionsToDelete)
                }
            }
        }
    }
}
