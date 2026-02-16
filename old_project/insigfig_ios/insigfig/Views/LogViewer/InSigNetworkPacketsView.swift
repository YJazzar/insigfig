//
//  InSigNetworkPacketsView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/4/24.
//

import SwiftUI

struct InSigNetworkPacketsView: View {
    @EnvironmentObject public var inSigSession: InSigSession
    @State private var loggedPackets: [LoggedNetworkPacket] = []

    var body: some View {
        List {
            ForEach(self.loggedPackets, id: \.uniqueId) { packet in
                NavigationLink(destination: {
                    PacketDetailedView(packet: packet)
                }, label: {
                    PacketRowView(packet: packet)
                })
            }
        }
        .onAppear {
            self.refresh()
        }
        .refreshable {
            self.refresh()
        }
        .navigationTitle("Network logs")
    }

    private func refresh() {
        self.loggedPackets = self.inSigSession.logger.loggedNetworkPackets
    }
}

struct PacketRowView: View {
    var packet: LoggedNetworkPacket

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                let didFail = self.packet.response?.didFail == true || self.packet.response == nil

                Text("\(self.packet.packetType.rawValue)")
                    .font(.subheadline)
                    .bold()
                    .foregroundStyle(.teal)
                Text("\(self.packet.route)")
                    .font(.footnote)
                    .foregroundStyle(didFail ? .red : .primary)
            }
            .monospaced()
            self.create_text("Sent at: ", DateUtils.prettyPrintDate(self.packet.sentAt))
            if let receivedAt = self.packet.response?.receivedAt {
                self.create_text("Received at: ", DateUtils.prettyPrintDate(receivedAt))
            }
        }
    }

    func create_text(_ label: String, _ value: String, _ useMonospace: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundColor(.secondary)

            if useMonospace {
                Text(value).fontDesign(.monospaced)
            } else {
                Text(value)
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PacketDetailedView: View {
    @State var packet: LoggedNetworkPacket

    init(packet: LoggedNetworkPacket) {
        self.packet = packet
    }

    var body: some View {
        ScrollView {
            PacketRowView(packet: self.packet)
            Divider()
            self.HeadersInfo(title: "Request Headers", self.packet.headers)
            Divider()
            self.BodyInfo()
            Divider()
            self.HeadersInfo(title: "Response Headers", self.packet.response?.headers)
            Divider()
            self.ResponseInfo()
            Divider()
            self.CallStackInfo()
        }.padding(EdgeInsets(top: 15, leading: 15, bottom: 0, trailing: 15))
    }

    @ViewBuilder
    private func HeadersInfo(title: String, _ headers: [LoggedNetworkPacket.HeaderKeyValue]?) -> some View {
        HStack {
            self.createTitle(title)

            Spacer()
        }
        if let headers {
            Grid {
                GridRow {
                    HStack {
                        Text("Key")
                        Spacer()
                    }
                    HStack {
                        Text("Value")
                        Spacer()
                    }

                }.gridColumnAlignment(.leading)
                    .foregroundStyle(.secondary)

                ForEach(headers) { headerRow in
                    GridRow {
                        Text(headerRow.headerKey)
                        Text(headerRow.headerValue)
                    }
                    .padding(.bottom, 10)
                }
                .monospaced()
                .font(.footnote)
            }
        } else {
            Text("No headers found")
        }
    }

    @ViewBuilder
    private func BodyInfo() -> some View {
        HStack {
            VStack(alignment: .leading) {
                self.createTitle("Body")
                if let body = self.packet.body {
                    Text("Data size: \(ByteCountFormatter().string(fromByteCount: Int64(body.count))) (\(body.count) bytes)")
                        .foregroundStyle(.secondary)
                        .monospaced()
                        .font(.footnote)
                }
            }
            Spacer()
        }

        Group {
            if let body = self.packet.body {
                if self.packet.isBodyJson == true {
                    ScrollView([.horizontal]) {
                        Text(String(body.prettyPrintedJSONString))
                    }
                }

            } else {
                Text("Nothing sent in body")
            }
        }
        .monospaced()
        .font(.footnote)
    }

    @ViewBuilder
    private func ResponseInfo() -> some View {
        HStack {
            VStack(alignment: .leading) {
                self.createTitle("Response")
                if let response = self.packet.response {
                    Text("Data size: \(ByteCountFormatter().string(fromByteCount: Int64(response.responseData.count))) (\(response.responseData.count) bytes)")
                        .foregroundStyle(.secondary)
                        .monospaced()
                        .font(.footnote)
                }
            }

            Spacer()
        }
        Group {
            if let response = self.packet.response {
                if response.didFail {
                    Text("Request failed")
                        .foregroundStyle(.red)
                }

                ScrollView([.horizontal]) {
                    Text(String(response.responseData.prettyPrintedJSONString))
                }

            } else {
                Text("No response recorded")
            }
        }
        .monospaced()
        .font(.footnote)
    }

    @ViewBuilder
    private func CallStackInfo() -> some View {
        HStack {
            self.createTitle("CallStack")
            Spacer()
        }

        ScrollView([.horizontal]) {
            VStack(alignment: .leading) {
                ForEach(self.packet.sentBy, id: \.self) { callStackLine in
                    Text(callStackLine)
                }
            }
        }
        .monospaced()
        .font(.footnote)
    }

    // Helper type
    struct LoggedNetworkPacketResponseData {
        public let receivedAt = Date.now
        public let didFail: Bool
        public let responseData: Data
    }

    func createTitle(_ label: String) -> some View {
        Text(label)
            .bold()
            .foregroundStyle(.teal)
    }
}
