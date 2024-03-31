//
//  SyncPackets.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/31/24.
//

import Foundation

enum SyncPackets {}

extension SyncPackets {
    /// Represents what the server expects to receive when we want to sync records
    public struct UploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var recipeDeltas: [CR_RecipeRecord] = []
        var categoryDeltas: [CR_CategoryRecord] = []
        var assetDeltas: [CR_AssetRecord] = []
    }

    /// Represents the server response after a successful sync happens
    public struct UploadResponse: Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var syncTokens: [CR_SyncToken]
    }

    /// Used when sending an receiving synced assets
    public struct AssetUploadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState?
        var asset: CR_AssetRecord
    }

    public struct DownloadRequest: Encodable, Decodable {
        var deviceSyncState: CR_DeviceSyncState
        var dataType: SyncPlan.SyncDataType
    }

    typealias DownloadResponse = UploadRequest
}
