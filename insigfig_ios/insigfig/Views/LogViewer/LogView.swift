//
//  LogView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import SwiftUI

struct InSigLogView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: InSigLog.CodingKeys.timestamp.rawValue, ascending: false)])
    var logs: FetchedResults<InSigLog>

    private var logger = LoggerFactory("LogView")

    var body: some View {
        GroupBox {
            ForEach(logs, id: \.self) { logLine in
                Text(logLine.msg ?? "-")
                    .fontDesign(.monospaced)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }.toolbar {
//            ToolbarItemGroup {
            ToolbarItem {
                Button {
                    logger.info("Hiiii")
                } label: {
                    Text("Add log")
                }
            }
//
        }
    }
}

struct LogView_Previews: PreviewProvider {
    static var previews: some View {
        InSigLogView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
        EmptyView()
    }
}
