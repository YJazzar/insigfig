//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: InSigError.CodingKeys.time.rawValue, ascending: false)]) var savedErrors: FetchedResults<InSigError>

    @State private var navigationPath: NavigationPath = .init()

    var body: some View {
        NavigationStack(path: self.$navigationPath) {
            List {
                ForEach(self.savedErrors) { error in
                    InSigErrorRowView(error: error)
                        .onTapGesture(count: 1) {
                            withAnimation(.linear(duration: 0.2)) {
                                self.navigationPath.append(error)
                            }
                        }
                }
                .onDelete(perform: self.deleteRows)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    self.DeleteAllButton()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
            }
            .navigationDestination(for: InSigError.self) { error in
                InSigErrorDetailedView(error: error)
            }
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
                _ = InSigError(title: "Failed to delet all objects", msg: "Buggy code in InSigErrorView.swift?", inner_err: String(describing: error))
            }

        } label: {
            Image(systemName: "trash")
            Text("Clear all")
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
