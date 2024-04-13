//
//  InSigErrorGroupBox.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/1/23.
//

import SwiftUI

struct InSigErrorRowView: View {
    var error: Persistent_InSigError

    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            Text(DateUtils.prettyPrintDate(error.time ?? Date.now))
                .monospaced()
                .font(.caption)

            self.create_text("Error:\t", error.title ?? "-")
            self.create_text("Msg:\t", error.msg ?? "-")
        }
        .onTapGesture(count: 2) {
            withAnimation {
                self.isExpanded.toggle()
            }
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
            }.frame(maxHeight: 135)
        }
    }
}

struct InSigErrorGroupBox_Previews: PreviewProvider {
    static var previews: some View {
        let context = LoggingPersistenceContext.getInstance().viewContext
        let newError = Persistent_InSigError(context: context)
        newError.title = "Test title"
        newError.msg = "Test message"
        newError.time = .now
        newError.call_stack = Thread.callStackSymbols
        newError.inner_err = "inner_err contents here"
        CoreDataUtils.safeSaveChanges(context)

        return InSigErrorRowView(error: newError)
    }
}
