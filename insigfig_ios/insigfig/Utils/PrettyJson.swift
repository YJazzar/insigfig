//
//  PrettyJson.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/9/24.
//

import Foundation

extension Encodable {
    func getPrettyJson() -> String {
        do {
            let jsonEncoder = ServerConnection.createEncoder()
            jsonEncoder.outputFormatting = .prettyPrinted
            let jsonData = try jsonEncoder.encode(self)
            return String(data: jsonData, encoding: .utf8) ?? "no data"
        }
        catch {}
        return "crashed"
    }
}
