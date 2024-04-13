//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    @ObservedObject public var viewData: InSigLogViewData
    @State private var detailedSheetShown: Bool = false
    @State private var errorSelected: Persistent_InSigError?

    var body: some View {
        List {
            ForEach(self.viewData.errors) { error in
                InSigErrorRowView(error: error)
                    .onTapGesture(count: 1) {
                        self.errorSelected = error
                        self.detailedSheetShown = true
                    }
            }
            .onDelete(perform: self.viewData.deleteErrors)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                self.deleteAllButton()
            }
//            ToolbarItem(placement: .navigationBarTrailing) {
//                EditButton()
//            }
        }
        .sheet(isPresented: self.$detailedSheetShown) {
            InSigErrorDetailedView(error: self.$errorSelected)
        }
    }

    func deleteAllButton() -> some View {
        Button {
            self.viewData.deleteAllErrors()
        } label: {
            Image(systemName: "trash")
                .foregroundColor(Color.red)
            Text("Clear all")
                .foregroundColor(Color.red)
        }
    }

}

//
// struct InSigErrorView_Previews: PreviewProvider {
//    static var previews: some View {
//        InSigErrorView(viewData: <#T##InSigLogViewData#>)
//            .addMockEnvObjects()
//        EmptyView()
//    }
// }
