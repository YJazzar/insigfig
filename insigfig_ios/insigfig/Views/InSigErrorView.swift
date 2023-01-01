//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorGroupBox: View {
    var error: InSigError

    @State private var isExpanded: Bool = false

    var body: some View {
        VStack {
            GroupBox {
                self.create_text("Error: ", error.title ?? "No title")
                Text(error.msg ?? "no msg")

                DisclosureGroup("More Details", isExpanded: self.$isExpanded) {
                    self.create_more_details_contents(error)
                }
            }.padding(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
        }
    }

    func create_text(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(Color.red)
            Text(value)
        }
    }

    func create_more_details_contents(_ error: InSigError) -> some View {
        VStack(alignment: .leading) {
            self.create_text("Message \t", error.msg ?? "no msg pt 2")
            self.create_text("Time\t\t", DateUtils.getDateAsStr(error.time ?? Date.now))

            ScrollView(.horizontal) {
                Text((error.call_stack ?? []).joined(separator: "\n"))
                    .fontDesign(.monospaced)
            }
        }
    }
}

struct InSigErrorView: View {
    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: InSigError.CodingKeys.time.rawValue, ascending: false)]) var savedErrors: FetchedResults<InSigError>

    @State private var expandedIndex: [Bool] = [true]

    var body: some View {
        ScrollView([.vertical]) {
            ForEach(self.savedErrors) { error in
                InSigErrorGroupBox(error: error)
            }
        }
    }
}

struct InSigErrorView_Previews: PreviewProvider {
    static var previews: some View {
        InSigErrorView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
//        InSigErrorView(error: InSigError("Preview title", "preview body"))
        EmptyView()
    }
}
