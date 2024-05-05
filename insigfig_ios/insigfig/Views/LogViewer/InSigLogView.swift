//
//  LogView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import SwiftUI

struct InSigLogView: View {
    private var logger = LoggerFactory("LogView")

    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var inSigSession: InSigSession

    @State private var showLongDate: Bool = false
    @State public var logs: [InSigLog] = []

    var body: some View {
        NavigationView {
            NavigationStack {
                ScrollView(.vertical) {
                    ScrollView(.horizontal) {
                        GroupBox {
                            VStack(alignment: .leading) {
                                ForEach(self.logs, id: \.self) { line in
                                    self.renderLogLine(logLine: line)
                                }
                            }
                        }
                    }.padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }

                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button("Show date") {
                                self.showLongDate.toggle()
                            }

                            Button("log test") {
                                self.logger.info("Test")
                                self.logger.debug("Test")
                                self.logger.error("Test")
                                self.logger.warning("Test")
                                self.logger.trace("Test")

                                let _ = InSigError.create(
                                    title: "Test title",
                                    msg: "Test message",
                                    inner_err: "inner_err contents here",
                                    call_stack: Thread.callStackSymbols)
                            }

                            NavigationLink(destination: {
                                InSigErrorView()
                            }, label: {
                                Label("Errors", systemImage: "xmark.circle.fill")
                            })

                            NavigationLink(destination: {
                                InSigNetworkPacketsView()
                            }, label: {
                                Label("Network activity", systemImage: "arrow.down.left.arrow.up.right")

                            })

                        } label: {
                            Label("", systemImage: "ellipsis.circle.fill")
                                .symbolRenderingMode(.hierarchical)
                        }
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear {
            self.refresh()
        }
        .refreshable {
            self.refresh()
        }
    }

    public func refresh() {
        self.logs = self.inSigSession.logger.logMessages
    }

    func renderLogLine(logLine: InSigLog) -> some View {
        HStack {
            self.logTimeText(logLine)
            self.logLevelText(logLine)
            Text(logLine.msg)
                .frame(alignment: .leading)
        }
        .monospaced()
        .font(.caption)
    }

    func logLevelText(_ logLine: InSigLog) -> some View {
        var color = Color.gray

        var text = "[" + logLine.level.rawValue + "]"

        while text.count < 7 {
            text = text + " "
        }

        if logLine.level == .info {
            color = Color.green
        } else if logLine.level == .error {
            color = Color.red
        } else if logLine.level == .warning {
            color = Color.yellow
        } else if logLine.level == .debug {
            color = Color.orange
        } else if logLine.level == .trace {
            color = Color.gray
        }

        return Text(text)
            .foregroundColor(color)
            .frame(alignment: .trailing)
    }

    func logTimeText(_ logLine: InSigLog) -> some View {
        let timeText = self.showLongDate ?
            DateUtils.prettyPrintDate(logLine.timestamp) :
            DateUtils.compactPrintDate(logLine.timestamp)

        return Text("[\(timeText)]")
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
