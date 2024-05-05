//
//  InSigNetworkPacketsView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/4/24.
//

import SwiftUI

struct InSigNetworkPacketsView: View {
    @EnvironmentObject public var inSigSession: InSigSession

    var body: some View {
        List {
            ForEach(self.inSigSession.logger.loggedNetworkPackets, id: \.uniqueId) { packet in
                NavigationLink(destination: {
                    PacketDetailedView(packet: packet)
                }, label: {
                    PacketRowView(packet: packet)
                })
            }
        }
    }
}

struct PacketRowView: View {
    var packet: LoggedNetworkPacket

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("\(self.packet.packetType.rawValue)")
                    .font(.subheadline)
                Text("\(self.packet.route)")
                    .font(.footnote)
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

            self.BodyInfo()

            Divider()

            self.ResponseInfo()
        }.padding(EdgeInsets(top: 15, leading: 15, bottom: 0, trailing: 15))
    }

    @ViewBuilder
    private func HeadersInfo() -> some View {
        Grid {
            GridRow {
                Text("Key")
                Text("Value")
            }.bold()

            ForEach(self.packet.headers) { packet in

                GridRow {
                    Text(packet.headerKey)
                    Text(packet.headerValue)
                }

                Divider()
            }
            .monospaced()
            .font(.footnote)
        }
    }

    @ViewBuilder
    private func BodyInfo() -> some View {
        HStack {
            Text("Body:")
                .bold()
                .foregroundStyle(.primary)
            Spacer()
        }
        Group {
            if let body = self.packet.body {
                if self.packet.isBodyJson == true {
                    ScrollView([.horizontal]) {
                        Text(String(body.prettyPrintedJSONString))
                    }
                }
                Text("body raw data size: \(ByteCountFormatter().string(fromByteCount: Int64(body.count))) (\(body.count) bytes)")
                    .foregroundStyle(.secondary)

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
            Text("Response:")
                .bold()
                .foregroundStyle(.primary)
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

    // Helper type
    struct LoggedNetworkPacketResponseData {
        public let receivedAt = Date.now
        public let didFail: Bool
        public let responseData: Data
    }

    func create_text(_ label: String, _ value: String, useMonospace: Bool = false) -> some View {
        VStack(alignment: .leading) {
            Text(label)
                .foregroundColor(Color.red)

            if useMonospace {
                Text(value)
                    .monospaced()
                    .font(.subheadline)
            } else {
                Text(value)
                    .font(.subheadline)
            }
            Divider()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
