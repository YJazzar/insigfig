//
//  ServerConnection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Foundation
import Photos
import PopupView
import SwiftUI

// All the endpoints for the actix server
enum ServerEndpoints_GET: String {
    case whoamitest = "/user/whoami_test"
}

enum ServerEndpoints_POST: String {
    case afterRegistrationHook = "/user/after_registration"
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
        return envManager.activeEnvironment.serverUrl + type.rawValue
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
        guard let url = URL(string: getAddress(for: type)) else {
            return .failure(InSigError.create(
                title: "Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)",
                msg: "Check if URL config is right"
            ))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            kratosClient.addAuthHeaders(&request)

            var packetLog = LoggedNetworkPacket(
                sentFrom: .serverConnection,
                headers: request.allHTTPHeaderFields ?? [:],
                packetType: .GET,
                route: type.rawValue,
                body: nil,
                isBodyJson: nil,
                response: nil
            )
            defer {
                self.logger.logNetworkPacket(packetLog)
            }

            let (data, response) = try await URLSession.shared.data(for: request)
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
            let responseHeaders = (response as? HTTPURLResponse)?.allHeaderFields

            if let inSigErr = InSigError.tryDecodeError(from: data) {
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
                return .failure(inSigErr)
            }

            if let inSigSuccess = try? Self.createDecoder().decode(InSigSuccess<Payload>.self, from: data) {
                packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
                return .success(inSigSuccess)
            }

        } catch {
            print("HTTP Request Failed \(error)")
            return .failure(InSigError.create(
                title: "Failed to parse the HTTP response from \(type)",
                msg: "",
                inner_err: String(describing: error)
            ))
        }

        return .failure(InSigError.create(
            title: "Failed to parse the HTTP response from \(type)",
            msg: ""
        ))
    }

    func sendPostReq<Payload: Decodable>(_ type: ServerEndpoints_POST, headers: [String: String]? = nil, json: Codable) async -> InSigResult<Payload> {
        let jsonEncoder = ServerConnection.createEncoder()
        guard let jsonData = try? jsonEncoder.encode(json) else {
            return .failure(InSigError.create(
                title: "Cannot send an empty body in a POST request",
                msg: "Tried to send a post request, but coding the struct did not result in a json object"
            ))
        }
        return await self.sendPostReq(type, headers: headers, body: jsonData, isJsonData: true)
    }

    func sendPostReq<Payload: Decodable>(_ type: ServerEndpoints_POST, headers: [String: String]? = nil, body bodyData: Data? = nil, isJsonData: Bool = false) async -> InSigResult<Payload> {
        do {
            let response = await sendRawPostReq(type, headers: headers, body: bodyData, isJsonData: isJsonData)

            if case .failure(let inSigErr) = response {
                return .failure(inSigErr)
            }

            if case .success(let data) = response {
                let inSigSuccess = try Self.createDecoder().decode(InSigSuccess<Payload>.self, from: data)
                return .success(inSigSuccess)
            }

        } catch {
            print("HTTP Request Failed \(error)")
            return .failure(InSigError.create(
                title: "Failed to parse the HTTP response from \(type)",
                msg: "Is the main server running?",
                inner_err: String(describing: error)
            ))
        }

        return .failure(InSigError.create(
            title: "Failed to parse the HTTP response from \(type)",
            msg: "Is something wrong with the decodable object? Is the main server running?"
        ))
    }

    private func sendRawPostReq(_ type: ServerEndpoints_POST, headers: [String: String]? = nil, body bodyData: Data? = nil, isJsonData: Bool = false) async -> InSigResultNoSuccessWrapper<Data> {
        guard let url = URL(string: getAddress(for: type)) else {
            return .failure(InSigError.create(
                title: "Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)",
                msg: ""
            ))
        }

        print("sending to url: \(url)")
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.httpBody = bodyData

            if isJsonData {
                request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type") // the request is JSON
                request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Accept") // the expected response is also JSON
            }

            addHeaderToRequest(request: &request, headers: headers)
            kratosClient.addAuthHeaders(&request)

            var packetLog = LoggedNetworkPacket(
                sentFrom: .serverConnection,
                headers: request.allHTTPHeaderFields ?? [:],
                packetType: .POST,
                route: type.rawValue,
                body: bodyData,
                isBodyJson: isJsonData,
                response: nil
            )
            defer {
                self.logger.logNetworkPacket(packetLog)
            }

            let (data, response) = try await URLSession.shared.data(for: request)
            let responseHeaders = (response as? HTTPURLResponse)?.allHeaderFields
//            try? await Task.sleep(for: .seconds(2))
//            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
//            print(outputStr)

            if let inSigErr = InSigError.tryDecodeError(from: data) {
                packetLog.response = .init(didFail: true, responseData: data, headers: responseHeaders)
                return .failure(inSigErr)
            }

            packetLog.response = .init(didFail: false, responseData: data, headers: responseHeaders)
            return .success(data)
        } catch {
            print("HTTP Request Failed \(error)")
            return .failure(InSigError.create(
                title: "Failed to parse the HTTP response from \(type)",
                msg: "Is the main server running?",
                inner_err: String(describing: error)
            ))
        }
    }

    private func addHeaderToRequest(request: inout URLRequest, headers: [String: String]?) {
        guard let headers else { return }

        for key in headers.keys {
            let value = headers[key] ?? ""
            request.addValue(value, forHTTPHeaderField: key)
        }
    }
}

extension ServerConnection {
//    func sendImage(asset: PHAsset, metaData: [String: Any], imageUrl: URL?) async {
    ////        // image.pngData()
    ////        image.loadData(withTypeIdentifier: UTType.image.identifier, forItemProviderCompletionHandler: {
    ////            data, err in
    ////            Task {
    ////                print("Data: ", data)
    ////                let result = await Server.sendPostReq(.uploadImage, body: data)
    ////                print("Checking any errs: ", err)
    ////            }
    ////        })
//
    ////        let imageData = image.pngData()
//
//        var headers: [String: String] = [:]
//        if let date = asset.creationDate?.ISO8601Format() {
//            headers["creation_date"] = date
//        }
//        if let date = asset.modificationDate?.ISO8601Format() {
//            headers["modification_date"] = date
//        }
//
    ////        let temp = try? JSONSerialization.data(withJSONObject: metaData)
//        headers["metadata"] = "{}" // String(decoding: temp!, as: Unicode.UTF8.self)
//        headers["device_path"] = String(describing: imageUrl!)
//        headers["image_name"] = imageUrl!.lastPathComponent
//
//        let newData = try? Data(contentsOf: imageUrl!)
//        let result: InSigResult<String> = await sendPostReq(.uploadImage, headers: headers, body: newData)
//        print("Response from image upload: ")
//        print(result)
//    }

    func sendAssetRecord<Payload: Decodable>(assetPacket: SyncPackets.AssetDownloadRequest, data: Data) async -> InSigResult<Payload> {
        let payload = MultipartPacket()

        do {
            try payload.addJsonPart(name: "metadata", json: assetPacket)
            payload.addPngImagePart(name: "asset", data: data)
        } catch {
            _ = InSigError.create(
                title: "Failed to create a multipart packet",
                msg: "Was there a malformed json object passed?",
                inner_err: String(describing: error)
            )
        }

        return await sendPostReq(.uploadAsset, headers: payload.headers, body: payload.getPacketData())
    }

    func downloadAssetData(assetPacket: SyncPackets.AssetDownloadRequest) async -> InSigResultNoSuccessWrapper<Data> {
        do {
            let jsonEncoder = ServerConnection.createEncoder()
            let jsonData = try jsonEncoder.encode(assetPacket)
            return await sendRawPostReq(.downloadAsset, body: jsonData, isJsonData: true)
        } catch {
            let error = InSigError.create(
                title: "Failed to create a multipart packet",
                msg: "Was there a malformed json object passed?",
                inner_err: String(describing: error)
            )
            return .failure(error)
        }
    }
}
