//
//  LogView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import SwiftUI

struct InSigLogView: View {
    @Environment(\.managedObjectContext) private var viewContext

    private var logger = LoggerFactory("LogView")

    @StateObject private var viewData = InSigLogViewData()
    @State private var addPadding: Bool = false
    @State private var showLongDate: Bool = false

    var body: some View {
        NavigationView {
            ScrollView(.vertical) {
                ScrollView(.horizontal) {
                    GroupBox {
                        VStack(alignment: .leading) {
                            ForEach(self.viewData.logs, id: \.self) { line in
                                self.renderLogLine(logLine: line)
                            }
                        }
                    }.frame(minWidth: .infinity)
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

                    Button("log test") {
                        self.logger.error("thing")
                    }
                    NavigationLink("Error") { InSigErrorView() }
                }
                ToolbarItemGroup(placement: .navigationBarLeading) {
                    Button("Clear") {
                        self.viewData.deleteAllLogs()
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
                .frame(alignment: .leading)
        }
        .monospaced()
        .font(.caption)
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
            .foregroundColor(color)
            .frame(alignment: .trailing)
    }

    func logTimeText(_ logLine: InSigLog) -> some View {
        if let time = logLine.timestamp {
            let timeText = self.showLongDate ?
                DateUtils.prettyPrintDate(time) :
                DateUtils.compactPrintDate(time)

            return Text("[\(timeText)]")
                .foregroundColor(.gray)
                .frame(alignment: .trailing)
        }

        return Text("[-]")
            .foregroundColor(.gray)
            .frame(alignment: .trailing)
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
