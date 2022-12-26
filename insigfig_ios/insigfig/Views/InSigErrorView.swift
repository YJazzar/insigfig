//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    let error: InSigError

    @State private var showDetails: Bool = false

    var body: some View {
        ScrollView([.vertical]) {
            self.create_text("Error: ", self.error.title)
            Text(self.error.msg)

            GroupBox {
                DisclosureGroup("More Details", isExpanded: self.$showDetails) {
                    self.create_more_details_contents()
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

    func create_more_details_contents() -> some View {
        VStack(alignment: .leading) {
            self.create_text("Message \t", self.error.msg)
            self.create_text("Time\t\t", self.error.time)

            ScrollView(.horizontal) {
                Text(self.error.call_stack.joined(separator: "\n"))
                    .fontDesign(.monospaced)
            }
        }
    }
}

struct InSigErrorView_Previews: PreviewProvider {
    static var previews: some View {
        InSigErrorView(error: InSigError("Preview title", "preview body"))
    }
}
