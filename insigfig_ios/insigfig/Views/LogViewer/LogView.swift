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
        VStack {
            GroupBox {
                Text("Logs")
                self.LogLines()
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
        }.onAppear {
            self.logger.info("test log")
        }
    }

    func LogLines() -> some View {
        print(logs)
        return ForEach(logs, id: \.self) { logLine in
            Text(logLine.msg ?? "-")
                .fontDesign(.monospaced)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct InSigLogView_Previews: PreviewProvider {
    static var previews: some View {
        InSigLogView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
            .environmentObject(KratosClient())
            .environmentObject(UserSettings())
            .environmentObject(UserInfo())
        EmptyView()
    }
}
