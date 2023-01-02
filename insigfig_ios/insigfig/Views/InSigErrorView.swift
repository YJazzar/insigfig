//
//  InSigErrorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/25/22.
//

import SwiftUI

struct InSigErrorView: View {
    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: InSigError.CodingKeys.time.rawValue, ascending: false)]) var savedErrors: FetchedResults<InSigError>

    var body: some View {
        ScrollView([.vertical]) {
            ForEach(self.savedErrors) { error in
                InSigErrorGroupBox(error: error)
            }
        }
    }
    
    func refresh() {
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
