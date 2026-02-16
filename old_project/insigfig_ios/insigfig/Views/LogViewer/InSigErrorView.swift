//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    @EnvironmentObject public var inSigSession: InSigSession
    @State private var detailedSheetShown: Bool = false
    @State private var errorSelected: InSigError? = nil
    @State private var errors: [InSigError] = []

    var body: some View {
        List {
            ForEach(self.errors) { error in
                NavigationLink(destination: {
                    InSigErrorDetailedView(error: error)
                }, label: {
                    InSigErrorRowView(error: error)
                })
            }
        }
        .toolbar {
//            ToolbarItem(placement: .navigationBarTrailing) {
//                EditButton()
//            }
        }
        .onAppear {
            self.errors = self.inSigSession.logger.loggedErrorMessages
        }
        .navigationTitle("Error log")
    }

    public func refresh() {
        self.errors = self.inSigSession.logger.loggedErrorMessages
    }
}
