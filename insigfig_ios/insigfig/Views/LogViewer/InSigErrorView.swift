//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: InSigError.CodingKeys.time.rawValue, ascending: false)])
    var savedErrors: FetchedResults<InSigError>

    @State private var detailedSheetShown: Bool = false
    @State private var errorSelected: InSigError? = nil

    var body: some View {
        List {
            ForEach(self.savedErrors) { error in
                InSigErrorRowView(error: error)
                    .onTapGesture(count: 1) {
                        self.errorSelected = error
                        self.detailedSheetShown = true
                    }
            }
            .onDelete(perform: self.deleteRows)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                self.DeleteAllButton()
            }
//            ToolbarItem(placement: .navigationBarTrailing) {
//                EditButton()
//            }
        }
        .sheet(isPresented: self.$detailedSheetShown) {
            InSigErrorDetailedView(error: self.$errorSelected)
        }
    }

    func DeleteAllButton() -> some View {
        Button {
            for error in self.savedErrors {
                self.viewContext.delete(error)
            }
            do {
                try self.viewContext.save()
            } catch {
                _ = InSigError(
                    title: "Failed to delet all objects",
                    msg: "Buggy code in InSigErrorView.swift?",
                    inner_err: String(describing: error.localizedDescription))
            }

        } label: {
            Image(systemName: "trash")
                .foregroundColor(Color.red)
            Text("Clear all")
                .foregroundColor(Color.red)
        }
    }

    func deleteRows(_ indexSet: IndexSet) { indexSet.forEach { index in
        withAnimation {
            viewContext.delete(self.savedErrors[index])
        }
    }}
}

struct InSigErrorView_Previews: PreviewProvider {
    static var previews: some View {
        InSigErrorView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        EmptyView()
    }
}
