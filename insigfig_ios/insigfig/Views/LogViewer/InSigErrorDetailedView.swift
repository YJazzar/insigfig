//
//  InSigErrorDetailedView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import SwiftUI

struct InSigErrorDetailedView: View {
    @Binding var error: Persistent_InSigError?

    @State private var isExpanded = false

    var body: some View {
        if let error = self.error {
            ScrollView {
                self.create_text("Error:\t", error.title ?? "-")
                self.create_text("Msg:\t", error.msg ?? "-")
                self.create_text("Time\t", DateUtils.prettyPrintDate(error.time ?? Date.now))
                self.create_error_stack()
            }.padding(EdgeInsets(top: 15, leading: 15, bottom: 0, trailing: 15))
        } else {
            ProgressView()
        }
    }

    func create_text(_ label: String, _ value: String, useMonospace: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(label).foregroundColor(Color.red)

            if useMonospace {
                Text(value).fontDesign(.monospaced)
            } else {
                Text(value)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    func create_error_stack() -> some View {
        Group {
            if let inner_err = error?.inner_err, inner_err.count > 0 {
                self.create_text("Inner error: \t", inner_err, useMonospace: true)
            }

            ScrollView(.horizontal) {
                if let call_stack = error?.call_stack {
                    ForEach(call_stack, id: \.self) { callStackLine in
                        Text(callStackLine)
                            .fontDesign(.monospaced)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                } else {
                    Text("No call stack found")
                }
            }
        }
    }
}

struct InSigErrorDetailedView_Previews: PreviewProvider {
    static var previews: some View {
        let context = LoggingPersistenceContext.getInstance().viewContext
        let newError = Persistent_InSigError(context: context)
        newError.title = "Test title"
        newError.msg = "Test message"
        newError.time = .now
        newError.call_stack = Thread.callStackSymbols
        newError.inner_err = "inner_err contents here"
        CoreDataUtils.safeSaveChanges(context)

        return InSigErrorDetailedView(error: .constant(newError))
    }
}
