//
//  TnyByteActions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/9/23.
//

import Foundation
import MobileCoreServices
import PhotosUI
import UniformTypeIdentifiers

class TnyByteServerActions {
    /// Given a recipe record, this function will call up the process it such that all information
    /// related to the record will be synced up to the server
    static func sendRecipe(recipe: RecipeRecord) async throws {
        // Create the JSON data
        let jsonEncoder = Server.encoder
        let jsonData = try jsonEncoder.encode(recipe)

        print("RecipeRecord serialized:")
        print(String(data: jsonData, encoding: String.Encoding.utf8))

        let result = await Server.sendPostReq(.TB_syncRecipe, body: jsonData, isJsonData: true)
    }
}
