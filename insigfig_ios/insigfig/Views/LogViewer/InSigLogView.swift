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

    @State private var addPadding: Bool = false
    @State private var showLongDate: Bool = false

    var body: some View {
        NavigationView {
            ScrollView(.vertical) {
                ScrollView(.horizontal) {
                    GroupBox {
                        VStack(alignment: .leading) {
                            ForEach(logs, id: \.self) { line in
                                self.renderLogLine(logLine: line)
                            }
                        }
                    }
                }.padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
            .toolbar {
                ToolbarItemGroup {
                    Button("Padding") {
                        self.addPadding.toggle()
                    }
                    Button("Show date") {
                        self.showLongDate.toggle()
                    }
                    NavigationLink("Error") { InSigErrorView() }
                }
                ToolbarItemGroup(placement: .navigationBarLeading) {
                    Button("Clear") {
                        self.deleteAllLogs()
                    }
                }
            }
        }.navigationViewStyle(StackNavigationViewStyle())
    }

    func renderLogLine(logLine: InSigLog) -> some View {
        HStack {
            self.logTimeText(logLine)
            self.logLevelText(logLine)
            Text(logLine.msg ?? "-")
                .fontDesign(.monospaced)
                .frame(alignment: .leading)
        }
    }

    func logLevelText(_ logLine: InSigLog) -> some View {
        var color = Color.gray

        var text = "[" + logLine.level.rawValue + "]"
        if self.addPadding {
            while text.count < 8 {
                text = " " + text
            }
        }

        if logLine.level == .info {
            color = Color.green
        } else if logLine.level == .error {
            color = Color.red
        } else if logLine.level == .warning {
            color = Color.yellow
        } else if logLine.level == .debug {
            color = Color.orange
        }

        return Text(text)
            .fontDesign(.monospaced)
            .foregroundColor(color)
            .frame(alignment: .trailing)
    }

    func logTimeText(_ logLine: InSigLog) -> some View {
        if let time = logLine.timestamp {
            let timeText = self.showLongDate ?
                DateUtils.prettyPrintDate(time) :
                DateUtils.compactPrintDate(time)

            return Text("[\(timeText)]")
                .fontDesign(.monospaced)
                .foregroundColor(.gray)
                .frame(alignment: .trailing)
        }

        return Text("[-]")
            .fontDesign(.monospaced)
            .foregroundColor(.gray)
            .frame(alignment: .trailing)
    }

    func deleteAllLogs() {
        for log in self.logs {
            self.viewContext.delete(log)
        }
        do {
            try self.viewContext.save()
            self.logger.info("Cleared logs")
        } catch {
            _ = InSigError.create(
                title: "Failed to delete all objects",
                msg: "Buggy code in InSigErrorView.swift?",
                inner_err: String(describing: error))
            self.logger.error("Failed to delete logs")
        }
    }
}

struct InSigLogView_Previews: PreviewProvider {
    static var previews: some View {
        return
            NavigationView {
                InSigLogView()
                    .addMockEnvObjects()
            }
    }
}
