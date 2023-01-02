//
//  InSigErrorGroupBox.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/1/23.
//

import SwiftUI

struct InSigErrorGroupBox: View {
    var error: InSigError

    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            GroupBox {
                self.create_text("Error:\t", error.title ?? "-")
                self.create_text("Msg:\t", error.msg ?? "-")
                self.create_text("Time\t", DateUtils.prettyPrintDate(error.time ?? Date.now))

                DisclosureGroup("More Details", isExpanded: self.$isExpanded) {
                    self.create_more_details_contents(error)
                }
            }.padding(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
        }
    }

    func create_text(_ label: String, _ value: String, _ useMonospace: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(label).foregroundColor(Color.red)

            if useMonospace {
                Text(value).fontDesign(.monospaced)
            } else {
                Text(value)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    func create_more_details_contents(_ error: InSigError) -> some View {
        VStack(alignment: .leading) {
            if let inner_err = error.inner_err, inner_err.count > 0 {
                self.create_text("Inner error: \t", inner_err, true)
            }

            ScrollView(.horizontal) {
                if let call_stack = error.call_stack {
                    Text(call_stack.joined(separator: "\n"))
                        .fontDesign(.monospaced)
                } else {
                    Text("No call stack found")
                }
            }.frame(maxHeight: 350)
        }
    }
}

struct InSigErrorGroupBox_Previews: PreviewProvider {
    static var previews: some View {
        InSigErrorGroupBox(error: InSigError(title: "Test title", msg: "Test message", inner_err: "Test inner error"))
    }
}
