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

        let result = await withCheckedContinuation { continuation in
            AF.request(self.getAddress(for: type), headers: headers).response { response in
                let result: InSigResult<Payload> = self.parseResponse(responseHeaders: response.response?.headers ?? [:], responseBody: response.data, packetLog: &packetLog)
                continuation.resume(returning: result)
            }
        }

        self.logger.logNetworkPacket(packetLog)
        return result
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

        let result: InSigResult<Payload> = await withCheckedContinuation { continuation in
            AF.upload(bodyData, to: self.getAddress(for: type), headers: headers)
                .responseData { response in
                    let result: InSigResult<Payload> = self.parseResponse(responseHeaders: response.response?.headers ?? [:], responseBody: response.data, packetLog: &packetLog)
                    continuation.resume(returning: result)
                }
        }

        self.logger.logNetworkPacket(packetLog)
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
            debugPrint(inSigSuccess)
            debugPrint(data)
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

        self.logger.logNetworkPacket(packetLog)
        return result
    }

    func downloadAssetData(assetPacket: SyncPackets.AssetDownloadRequest, streamDataInto destURL: URL) async -> InSigError? {
        guard let jsonData = try? ServerConnection.createEncoder().encode(assetPacket) else {
            return InSigError.create(
                title: "Cannot send an empty body in a POST request",
                msg: "Tried to send a post request, but coding the struct did not result in a valid json object"
            )
        }

        if let errorWhileDeleting = FileManagerUtils.deleteOldAssetData(at: destURL) {
            return errorWhileDeleting
        }

        var headers: HTTPHeaders = [:]
        headers["Content-Type"] = "application/json; charset=utf-8" // the request is JSON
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

        guard var fileStreamer = FileStreamer.createStreamer(filePath: destURL) else {
            return InSigError.create(
                title: "Could not create a FileStreamer hat we can use to stream data into",
                msg: "This might happen if the filePath we were given during .init() was not valid"
            )
        }

        let result: (DataStreamRequest.Completion?, InSigError?) = await withCheckedContinuation { continuation in
            AF.streamRequest(
                self.getAddress(for: ServerEndpoints_POST.downloadAsset),
                method: .post,
                headers: headers,
                automaticallyCancelOnStreamError: true,
                requestModifier: { urlRequest in
                    urlRequest.httpBody = jsonData
                }
            ).responseStream { stream in
                // When we get new input from the stream
                if case .stream(.success(let data)) = stream.event {
                    if let inSigError = fileStreamer.write(data: data) {
                        stream.cancel()
                        continuation.resume(returning: (nil, inSigError))
                    }
                }

                // If an error happens
                else if case .stream(.failure) = stream.event {
                    let inSigError = InSigError.create(
                        title: "Something went wrong while downloading an asset",
                        msg: "This happened while streaming the download file."
                    )
                    continuation.resume(returning: (nil, inSigError))
                }

                // When the download is completed
                else if case .complete(let completedData) = stream.event {
                    continuation.resume(returning: (completedData, nil))
                }
            }
        }

        self.logger.logNetworkPacket(packetLog)
        return nil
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

extension ServerConnection {
    struct FileStreamer {
        private let fileHandle: FileHandle

        private init(fileHandle: FileHandle) {
            self.fileHandle = fileHandle
        }

        public static func createStreamer(filePath: URL) -> FileStreamer? {
            FileManagerUtils.createFileIfNotExists(at: filePath)
            guard let fileHandle = try? FileHandle(forWritingTo: filePath) else {
                return nil
            }

            return .init(fileHandle: fileHandle)
        }

        mutating func write(data: Data) -> InSigError? {
            self.fileHandle.seekToEndOfFile()
            do {
                try self.fileHandle.write(contentsOf: data)
                return nil
            }
            catch {
                return InSigError.create(
                    title: "Something wrong went while streaming data into a file handle",
                    msg: "See inner_err for more details",
                    inner_err: String(describing: error)
                )
            }
        }
    }
}
