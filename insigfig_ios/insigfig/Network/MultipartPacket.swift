//
//  MultipartPacket.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/30/23.
//

import Foundation

class MultipartPacket {
    private let jsonEncoder: JSONEncoder
    private let boundary: String
    private(set) var headers: [String: String]
    private var packetData: Data

    init() {
        self.jsonEncoder = ServerConnection.createEncoder()
        self.boundary = "7634567980gjc5467" // UUID().uuidString
        self.headers = [:]
        self.packetData = Data()

        self.headers["Content-Type"] = "multipart/form-data; boundary=\(self.boundary)"
    }

    private func addBoundary() {
        self.packetData.append("\r\n--\(self.boundary)\r\n".data(using: .utf8)!)
    }

    private func addEndingBoundary() {
        self.packetData.append("\r\n--\(self.boundary)--\r\n".data(using: .utf8)!)
    }

    public func addJsonPart(name partName: String, json: Encodable) throws {
        let jsonData = try self.jsonEncoder.encode(json)

        self.addBoundary()
        self.packetData.append("Content-Disposition: form-data; name=\"\(partName)\"\r\n".data(using: .utf8)!)
        self.packetData.append("Content-Type: application/json\r\n\r\n".data(using: .utf8)!)
        self.packetData.append(jsonData)
        self.packetData.append("\r\n".data(using: .utf8)!)
    }

    public func addPngImagePart(name partName: String, fileName: String, data: Data) {
        self.addBoundary()
        self.packetData.append("Content-Disposition: form-data; name=\"\(partName)\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        self.packetData.append("Content-Type: image/png\r\n\r\n".data(using: .utf8)!)
        self.packetData.append(data)
    }

    public func getPacketData() -> Data {
        self.addEndingBoundary()
        return self.packetData
    }

//    func sendImageMultipart(asset: PHAsset, metaData: [String: Any], imageUrl: URL?) async {
//        // generate boundary string using a unique per-app string
//        let boundary = UUID().uuidString
//
//        var headers: [String: String] = [:]
//        headers["Content-Type"] = "multipart/form-data; boundary=\(boundary)"
//
//        var payload = Data()
//
//        let metadata = "{ \"image_name\": \"some image name here\", \"device_path\": \"some device path here\" } "
//        let imageData = try? Data(contentsOf: imageUrl!)
//
//        // Add the image data to the raw http request data
//        payload.append("\r\n--\(boundary)\r\n".data(using: .utf8)!)
//        payload.append("Content-Disposition: form-data; name=\"metadata\"; \r\n".data(using: .utf8)!)
//        payload.append("Content-Type: application/json\r\n\r\n".data(using: .utf8)!)
//        payload.append(metadata.data(using: .utf8)!)
//
//        // Add the image data to the raw http request data
//        payload.append("\r\n--\(boundary)\r\n".data(using: .utf8)!)
//        payload.append("Content-Disposition: form-data; name=\"\(String(describing: imageUrl!))\"; filename=\"\(imageUrl!.lastPathComponent)\"\r\n".data(using: .utf8)!)
//        payload.append("Content-Type: image/png\r\n\r\n".data(using: .utf8)!)
//        payload.append(imageData!)
//        payload.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
//
//        //        print(String(decoding: payload, as: UTF8.self))
//        let result: InSigResult<String> = await sendPostReq(.uploadImageMultipart, headers: headers, body: payload)
//        print("Response from image upload: ")
//        print(result)
//    }
}
