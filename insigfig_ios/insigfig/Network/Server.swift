////
////  Server.swift
////  insigfig
////
////  Created by Yousuf Jazzar on 11/24/22.
////
//
// import Foundation
// import SwiftUI
//
//// let ServerURL = "http://127.0.0.1"
//// let ServerURL = "http://192.168.0.102"
//
//// All the endpoints for the actix server
// enum ServerEP_GET: String {
//    case whoamitest = "/user/whoami_test"
//
//    static func getAddr(_ type: Self) -> String {
//        return EnvironmentManager.activeEnvironment.ServerUrl + type.rawValue
//    }
// }
//
// enum ServerEP_POST: String {
//    case afterRegistrationHook = "/user/after_registration"
//    case uploadImage = "/photos/upload_image"
//    case sendSyncPacket = "/sync_hub/upload/sync_packet"
//    case getDeviceUpdates = "/sync_hub/download/device_updates"
//    case randomPayload = "/randomPayload"
//
//    static func getAddr(_ type: Self) -> String {
//        return EnvironmentManager.activeEnvironment.ServerUrl + type.rawValue
//    }
// }
//
// enum Server {
//    /// Configures a JSONDecoder so that all dates are parsed using  the correct server date format
//    static var decoder: JSONDecoder {
//        let formatterWithMs = ISO8601DateFormatter()
//        formatterWithMs.timeZone = TimeZone(identifier: "UTC")
//        formatterWithMs.formatOptions = [.withFullDate, .withFullTime, .withFractionalSeconds]
//        let iso8601Formatter = ISO8601DateFormatter()
//        iso8601Formatter.timeZone = TimeZone(identifier: "UTC")
//
//        let d = JSONDecoder()
////        d.dateDecodingStrategy = .formatted(DateUtils.iso8601DateFormatter)
//        d.dateDecodingStrategy = .custom { decoder in
//            let container = try decoder.singleValueContainer()
//            let dateString = try container.decode(String.self)
//
//            if let date = iso8601Formatter.date(from: dateString) {
//                return date
//            }
//            if let date = formatterWithMs.date(from: dateString) {
//                return date
//            }
//
//            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date string \(dateString)")
//        }
//
//        return d
//    }
//
//    /// Configures a JSONEncoder so that all dates are parsed using  the correct server date format
//    static var encoder: JSONEncoder {
//        let formatterWithMs = ISO8601DateFormatter()
//        formatterWithMs.timeZone = TimeZone(identifier: "UTC")
//        formatterWithMs.formatOptions = [.withFullDate, .withFullTime, .withFractionalSeconds]
//
//        let e = JSONEncoder()
////        e.dateEncodingStrategy = .iso8601
//        e.dateEncodingStrategy = .custom { date, encoder in
//            var container = encoder.singleValueContainer()
//            let dateString = formatterWithMs.string(from: date)
//            try container.encode(dateString)
//        }
//
//        return e
//    }
//
//    static func sendGetReq<Payload: Decodable>(_ type: ServerEP_GET) async -> InSigResult<Payload> {
//        guard let url = URL(string: ServerEP_GET.getAddr(type)) else {
//            return .failure(InSigError(title: "Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)", msg: "Check if URL config is right"))
//        }
//
//        do {
//            var request = URLRequest(url: url)
//            request.httpMethod = "GET"
//            KratosClient.addAuthHeaders(&request)
//
//            let (data, _) = try await URLSession.shared.data(for: request)
//            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
//            print(outputStr)
//
//            if let inSigErr = try? Server.decoder.decode(InSigError.self, from: data) {
//                return .failure(inSigErr)
//            }
//
//            if let inSigSuccess = try? Server.decoder.decode(InSigSuccess<Payload>.self, from: data) {
//                return .success(inSigSuccess)
//            }
//
//        } catch {
//            print("HTTP Request Failed \(error)")
//            return .failure(InSigError(title: "Failed to parse the HTTP response from \(type)", msg: "", inner_err: String(describing: error)))
//        }
//
//        return .failure(InSigError(title: "Failed to parse the HTTP response from \(type)", msg: ""))
//    }
//
//    static func sendPostReq<Payload: Decodable>(_ type: ServerEP_POST, headers: [String: String]? = nil, body bodyData: Data? = nil, isJsonData: Bool = false) async -> InSigResult<Payload> {
//        guard let url = URL(string: ServerEP_POST.getAddr(type)) else {
//            return .failure(InSigError(title: "Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)", msg: ""))
//        }
//
//        do {
//            var request = URLRequest(url: url)
//            request.httpMethod = "POST"
//            request.httpBody = bodyData
//            print("Sending body data: \(String(data: bodyData ?? Data(), encoding: .utf8))")
//            if isJsonData {
//                request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type") // the request is JSON
//                request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Accept") // the expected response is also JSON
//            }
//
//            Server.addHeaderToRequest(request: &request, headers: headers)
//            KratosClient.addAuthHeaders(&request)
//
//            let (data, _) = try await URLSession.shared.data(for: request)
//            try? await Task.sleep(for: .seconds(2))
//            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
//            print(outputStr)
//
//            if let inSigErr = try? Server.decoder.decode(InSigError.self, from: data) {
//                return .failure(inSigErr)
//            }
//
//            let inSigSuccess = try Server.decoder.decode(InSigSuccess<Payload>.self, from: data)
//            return .success(inSigSuccess)
//
//        } catch {
//            print("HTTP Request Failed \(error)")
//            return .failure(InSigError(title: "Failed to parse the HTTP response from \(type)", msg: "Is the main server running?", inner_err: String(describing: error)))
//        }
//
//        return .failure(InSigError(title: "Failed to parse the HTTP response from \(type)", msg: "Is something wrong with the decodable object? Is the main server running?"))
//    }
//
//    private static func addHeaderToRequest(request: inout URLRequest, headers: [String: String]?) {
//        guard let headers else { return }
//
//        for key in headers.keys {
//            let value = headers[key] ?? ""
//            request.addValue(value, forHTTPHeaderField: key)
//        }
//    }
// }
