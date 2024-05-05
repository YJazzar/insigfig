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
            return String(data: jsonData, encoding: .utf8) ?? "no data found while running Encodable.getPrettyJson()"
        }
        catch {
            return "Threw error while running Encodable.getPrettyJson()"
        }
    }
}

extension Data {
    var prettyPrintedJSONString: NSString { /// NSString gives us a nice sanitized debugDescription
        guard let object = try? JSONSerialization.jsonObject(with: self, options: []),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]),
              let prettyPrintedString = NSString(data: data, encoding: String.Encoding.utf8.rawValue) else { return "no data found while running Encodable.getPrettyJson()" }

        return prettyPrintedString
    }
}
