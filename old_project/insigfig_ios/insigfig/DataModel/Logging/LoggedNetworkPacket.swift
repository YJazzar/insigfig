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
    public let sentAt: Date
    public let sentFrom: SentFrom
    public let sentBy: [String]
    public let headers: [HeaderKeyValue]
    public let packetType: PacketType
    public let route: String
    public let body: Data?
    public let isBodyJson: Bool?

    // Stuff about the response
    public var response: LoggedNetworkPacketResponseData?

    init(sentFrom: SentFrom,
         headers: [String: String],
         packetType: PacketType,
         route: String,
         body: Data?, isBodyJson: Bool?,
         response: LoggedNetworkPacketResponseData? = nil)
    {
        self.sentAt = .now
        self.sentFrom = sentFrom
        self.sentBy = Thread.callStackSymbols
        self.packetType = packetType
        self.route = route
        self.body = body
        self.isBodyJson = isBodyJson
        self.response = response
        self.headers = headers.compactMap { headerRow in
            HeaderKeyValue(headerKey: headerRow.key, headerValue: headerRow.value)
        }
    }

    // MARK: Helper types
    enum PacketType: String {
        case GET
        case POST
    }

    enum SentFrom: String {
        case serverConnection
        case kratosClient
    }

    struct HeaderKeyValue: Identifiable {
        // ID used for SwiftUI
        public let id = UUID()
        public let headerKey: String
        public let headerValue: String
    }

    struct LoggedNetworkPacketResponseData {
        public let receivedAt = Date.now
        public let didFail: Bool
        public let responseData: Data
        public let headers: [HeaderKeyValue]

        init(didFail: Bool, responseData: Data, headers: [AnyHashable: Any]?) {
            self.didFail = didFail
            self.responseData = responseData
            self.headers = (headers ?? [:]).compactMap { key, value in
                HeaderKeyValue(headerKey: String(describing: key), headerValue: String(describing: value))
            }
        }
    }
}
