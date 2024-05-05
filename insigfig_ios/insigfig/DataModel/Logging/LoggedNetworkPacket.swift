//
//  LoggedNetworkPacket.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/4/24.
//

import Foundation

struct LoggedNetworkPacket {
    // ID used by SwiftUI
    public let uniqueId = UUID()

    // Stuff about how this packet was sent
    public let sentAt: Date = .now
    public let headers: [HeaderKeyValue]
    public let packetType: PacketType
    public let getRoute: ServerEndpoints_GET?
    public let postRoute: ServerEndpoints_POST?
    public let body: Data?
    public let isBodyJson: Bool?

    // Stuff about the response
    public var response: LoggedNetworkPacketResponseData?

    init(headers: [String: String],
         packetType: PacketType,
         getRoute: ServerEndpoints_GET?,
         postRoute: ServerEndpoints_POST?,
         body: Data?, isBodyJson: Bool?,
         response: LoggedNetworkPacketResponseData? = nil)
    {
        self.headers = headers.enumerated().compactMap { _, headerRow in
            HeaderKeyValue(headerKey: headerRow.key, headerValue: headerRow.value)
        }
        self.packetType = packetType
        self.getRoute = getRoute
        self.postRoute = postRoute
        self.body = body
        self.isBodyJson = isBodyJson
        self.response = response
    }

    // Helper type
    enum PacketType: String {
        case GET
        case POST
    }

    // Helper type
    struct LoggedNetworkPacketResponseData {
        public let receivedAt = Date.now
        public let didFail: Bool
        public let responseData: Data
    }

    struct HeaderKeyValue: Identifiable {
        // ID used for SwiftUI
        public let id = UUID()
        public let headerKey: String
        public let headerValue: String
    }
}
