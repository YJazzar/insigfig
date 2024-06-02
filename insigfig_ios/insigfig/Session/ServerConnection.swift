//
//  ServerConnection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Alamofire
import Foundation
import Photos
import SwiftUI

// All the endpoints for the actix server
enum ServerEndpoints_GET: String {
    case whoamitest = "/user/whoami_test"
    case afterRegistrationHook = "/user/after_registration"
}

enum ServerEndpoints_POST: String {
    case uploadAsset = "/sync_hub/upload/asset_packet"
    case downloadAsset = "/sync_hub/download/asset_packet"
    case registerDevice = "/sync_hub/register_device"
    case sendSyncPacket = "/sync_hub/upload/sync_packet"
    case getDeviceUpdates = "/sync_hub/download/device_updates"
    case randomPayload = "/randomPayload"
}

class ServerConnection: ObservableObject {
    // Dependencies
    private var envManager: EnvironmentManager
    private var kratosClient: KratosClient
    private var logger: LoggingManager

    init(_ env: EnvironmentManager, _ kratos: KratosClient, _ logger: LoggingManager) {
        self.envManager = env
        self.kratosClient = kratos
        self.logger = logger
    }

    func getAddress<EndpointEnum: RawRepresentable>(for type: EndpointEnum) -> String where EndpointEnum.RawValue == String {
        return self.envManager.activeEnvironment.serverUrl + type.rawValue
    }
}

extension ServerConnection {
    /// Configures a JSONDecoder so that all dates are parsed using  the correct server date format
    public static func createDecoder() -> JSONDecoder {
        let formatterWithMs = ISO8601DateFormatter()
        formatterWithMs.timeZone = TimeZone(identifier: "UTC")
        formatterWithMs.formatOptions = [.withFullDate, .withFullTime, .withFractionalSeconds]
        let iso8601Formatter = ISO8601DateFormatter()
        iso8601Formatter.timeZone = TimeZone(identifier: "UTC")

        let decoder = JSONDecoder()
//        decoder.dateDecodingStrategy = .formatted(DateUtils.iso8601DateFormatter)
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            if let date = iso8601Formatter.date(from: dateString) {
                return date
            }
            if let date = formatterWithMs.date(from: dateString) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date string \(dateString)")
        }

        return decoder
    }

    /// Configures a JSONEncoder so that all dates are parsed using  the correct server date format
    public static func createEncoder() -> JSONEncoder {
        let formatterWithMs = ISO8601DateFormatter()
        formatterWithMs.timeZone = TimeZone(identifier: "UTC")
        formatterWithMs.formatOptions = [.withFullDate, .withFullTime, .withFractionalSeconds]

        let encoder = JSONEncoder()
//        encoder.dateEncodingStrategy = .iso8601
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            let dateString = formatterWithMs.string(from: date)
            try container.encode(dateString)
        }

        return encoder
    }

    func sendGetReq<Payload: Decodable>(_ type: ServerEndpoints_GET) async -> InSigResult<Payload> {
        let url = self.getAddress(for: type)

        var headers: HTTPHeaders = [:]
        self.kratosClient.addAuthHeaders(&headers)

        var packetLog = LoggedNetworkPacket(
            sentFrom: .serverConnection,
            headers: headers.dictionary,
            packetType: .GET,
            route: type.rawValue,
            body: nil,
            isBodyJson: nil,
            response: nil
        )
        self.logger.logNetworkPacket(packetLog)

        let result = await withCheckedContinuation { continuation in
            AF.request(self.getAddress(for: type), headers: headers).response { response in
                let result: InSigResult<Payload> = self.parseResponse(responseHeaders: response.response?.headers ?? [:], responseBody: response.data, packetLog: &packetLog)
                continuation.resume(returning: result)
            }
        }

        return .failure(InSigError.create(
            title: "Failed to parse the HTTP response from \(type)",
            msg: ""
        ))
    }

    func sendPostReq<Payload: Decodable>(_ type: ServerEndpoints_POST, headers passedHeaders: HTTPHeaders? = nil, body: Codable) async -> InSigResult<Payload> {
        guard let bodyData = try? ServerConnection.createEncoder().encode(body) else {
            return .failure(InSigError.create(
                title: "Cannot send an empty body in a POST request",
                msg: "Tried to send a post request, but coding the struct did not result in a valid json object"
            ))
        }

        // Set up the headers
        var headers = passedHeaders ?? [:]
        headers["Content-Type"] = "application/json; charset=utf-8" // the request is JSON
        headers["Accept"] = "application/json; charset=utf-8" // the expected response is also JSON
        self.kratosClient.addAuthHeaders(&headers)

        var packetLog = LoggedNetworkPacket(
            sentFrom: .serverConnection,
            headers: headers.dictionary,
            packetType: .POST,
            route: type.rawValue,
            body: bodyData,
            isBodyJson: true,
            response: nil
        )
        self.logger.logNetworkPacket(packetLog)

        let result: InSigResult<Payload> = await withCheckedContinuation { continuation in
            AF.upload(bodyData, to: self.getAddress(for: type), headers: headers)
                .responseData { response in
                    let result: InSigResult<Payload> = self.parseResponse(responseHeaders: response.response?.headers ?? [:], responseBody: response.data, packetLog: &packetLog)
                    continuation.resume(returning: result)
                }
        }

        return result
    }

    private func parseResponse<Payload: Decodable>(responseHeaders: HTTPHeaders, responseBody: Data?, packetLog: inout LoggedNetworkPacket) -> InSigResult<Payload> {
        print("parsing response")
        // Make sure we have data
        guard let data = responseBody else {
            return .failure(InSigError.create(title: "Server responded with no data", msg: "No data in response while sending asset to server"))
        }

        print("parsing response 1")

        // See if we got an error first
        if let inSigErr = InSigError.tryDecodeError(from: data) {
            packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders.dictionary)
            return .failure(inSigErr)
        }

        print("parsing response 2")
        // Happy path
        if let inSigSuccess = try? Self.createDecoder().decode(InSigSuccess<Payload>.self, from: data) {
            packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders.dictionary)
            return .success(inSigSuccess)
        }

        print("parsing response 3")
        packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders.dictionary)
        return .failure(InSigError.create(
            title: "Coult not parse server response",
            msg: "See inner_err for the data returned by the server",
            inner_err: String(data: data, encoding: .utf8)
        ))
    }
}

extension ServerConnection {
    func sendAssetRecord<Payload: Decodable>(assetPacket: SyncPackets.AssetDownloadRequest, dataFilePath: URL) async -> InSigResult<Payload> {
        // Make sure we can encode the body
        guard let encodedMetaData = try? ServerConnection.createEncoder().encode(assetPacket) else {
            return .failure(InSigError.create(title: "Failed to encode the asset's metadata", msg: "Something went terribly wrong while trying to encode a struct"))
        }

        // Get the auth headers
        var headers: HTTPHeaders = [:]
        self.kratosClient.addAuthHeaders(&headers)

        // Log that we're about to send a packet
        var packetLog = LoggedNetworkPacket(
            sentFrom: .serverConnection,
            headers: headers.dictionary,
            packetType: .POST,
            route: ServerEndpoints_POST.uploadAsset.rawValue,
            body: encodedMetaData,
            isBodyJson: nil,
            response: nil
        )
        self.logger.logNetworkPacket(packetLog)

        let result: InSigResult<Payload> = await withCheckedContinuation { continuation in
            AF.upload(
                multipartFormData: { multipartFormData in
                    multipartFormData.append(encodedMetaData, withName: "metadata")
                    multipartFormData.append(dataFilePath, withName: "asset")
                },
                to: self.getAddress(for: ServerEndpoints_POST.uploadAsset),
                headers: headers
            )
            .responseData { response in
                debugPrint(response)
                let result: InSigResult<Payload> = self.parseResponse(responseHeaders: response.response?.headers ?? [:], responseBody: response.data, packetLog: &packetLog)
                continuation.resume(returning: result)
            }
        }

        return result
    }

    func downloadAssetData(assetPacket: SyncPackets.AssetDownloadRequest) async -> InSigResultNoSuccessWrapper<Data> {
        guard let jsonData = try? ServerConnection.createEncoder().encode(assetPacket) else {
            return .failure(InSigError.create(
                title: "Cannot send an empty body in a POST request",
                msg: "Tried to send a post request, but coding the struct did not result in a valid json object"
            ))
        }

        var headers: HTTPHeaders = [:]
        self.kratosClient.addAuthHeaders(&headers)

        var packetLog = LoggedNetworkPacket(
            sentFrom: .serverConnection,
            headers: headers.dictionary,
            packetType: .POST,
            route: ServerEndpoints_POST.downloadAsset.rawValue,
            body: jsonData,
            isBodyJson: true,
            response: nil
        )
        self.logger.logNetworkPacket(packetLog)

        let result: InSigResultNoSuccessWrapper<Data> = await withCheckedContinuation { continuation in
            AF.upload(jsonData, to: self.getAddress(for: ServerEndpoints_POST.downloadAsset), headers: headers)
                .responseData { response in
                    let result: InSigResultNoSuccessWrapper<Data> = self.parseDownloadAssetResponse(response: response, packetLog: &packetLog)
                    continuation.resume(returning: result)
                }
        }

        return result
    }

    private func parseDownloadAssetResponse(response: AFDataResponse<Data>, packetLog: inout LoggedNetworkPacket) -> InSigResultNoSuccessWrapper<Data> {
        let responseHeaders = response.response?.allHeaderFields ?? [:]

        // Make sure we have data
        guard let data = response.data else {
            return .failure(InSigError.create(title: "Server responded with no data", msg: "No data in response while sending asset to server"))
        }

        // See if we got an error first
        if let inSigErr = InSigError.tryDecodeError(from: data) {
            packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
            return .failure(inSigErr)
        }

        // Happy path
        packetLog.response = .init(
            didFail: false,
            responseData: String("Raw data size: \(ByteCountFormatter().string(fromByteCount: Int64(data.count))) (\(data.count) bytes)").data(using: .utf8) ?? Data(),
            headers: responseHeaders
        )
        return .success(data)
    }
}
