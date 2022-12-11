//
//  Server.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Foundation
import SwiftUI

// let ServerURL = "http://127.0.0.1"
// let ServerURL = "http://192.168.0.102"

// All the endpoints for the actix server
enum ServerEP_GET: String {
    case whoamitest = "/user/whoami_test"

    static func getAddr(_ type: Self) -> String {
        return Server.Url + type.rawValue
    }
}

enum ServerEP_POST: String {
    case afterRegistrationHook = "/user/after_registration"
    case uploadImage = "/photos/upload_image"

    static func getAddr(_ type: Self) -> String {
        return Server.Url + type.rawValue
    }
}

enum Server {
    static let Url = "http://192.168.0.102:5678"

    static func sendGetReq(_ type: ServerEP_GET) async -> Result<InSigSuccess, InSigError> {
        guard let url = URL(string: ServerEP_GET.getAddr(type)) else {
            return .failure(InSigError("Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)"))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            KratosClient.addAuthHeaders(&request)

            let (data, _) = try await URLSession.shared.data(for: request)
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
            print(outputStr)

            if let inSigErr = try? JSONDecoder().decode(InSigError.self, from: data) {
                return .failure(inSigErr)
            }

            if let inSigSuccess = try? JSONDecoder().decode(InSigSuccess.self, from: data) {
                return .success(inSigSuccess)
            }

        } catch {
            print("HTTP Request Failed \(error)")
        }

        return .failure(InSigError("Failed to parse the HTTP response from \(type)"))
    }

    static func sendPostReq(_ type: ServerEP_POST, headers: [String: String]? = nil, body bodyData: Data? = nil) async -> Result<InSigSuccess, InSigError> {
        guard let url = URL(string: ServerEP_POST.getAddr(type)) else {
            return .failure(InSigError("Error while creating the URL object for the server request: \(type) that operates on: \(type.rawValue)"))
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.httpBody = bodyData
            Server.addHeaderToRequest(request: &request, headers: headers)
            KratosClient.addAuthHeaders(&request)

            let (data, _) = try await URLSession.shared.data(for: request)
            let outputStr = (String(data: data, encoding: String.Encoding.utf8) ?? "Error: could not parse body into string") as String
            print(outputStr)

            if let inSigErr = try? JSONDecoder().decode(InSigError.self, from: data) {
                return .failure(inSigErr)
            }

            if let inSigSuccess = try? JSONDecoder().decode(InSigSuccess.self, from: data) {
                return .success(inSigSuccess)
            }
        } catch {
            print("HTTP Request Failed \(error)")
        }

        return .failure(InSigError("Failed to parse the HTTP response from \(type)"))
    }

    private static func addHeaderToRequest(request: inout URLRequest, headers: [String: String]?) {
        guard let headers else { return }

        for key in headers.keys {
            let value = headers[key] ?? ""
            request.addValue(value, forHTTPHeaderField: key)
        }
    }
}
