//
//  CR_AssetRecord.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/5/23.
//

import CoreData
import Foundation

public struct CR_AssetRecord: CodableRecordProtocol {
    public typealias DestRecord = AssetRecord

    var caption: String?
    var fileName: String
    var videoDuration: Double?
    var assetCreationDate: Date?
    var assetModificationDate: Date?
    var originalIdentifier: String? // Should be defined if this is a cloned asset
    var assetType: AssetRecordType
    var assetDescriptor: AssetRecordDescriptor
    var srcServerDeviceId: UUID
    var syncToken: CR_SyncToken

    // It's never actually sent to the server
    @CodableIgnored
    var clientProps: CR_AssetRecordClientProps?

    public func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> AssetRecord {
        let destRecord: AssetRecord? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let assetRecord = destRecord ?? CoreDataUtils.fetchRecord(vc, usingRef: self.syncToken.id, usingRequest: AssetRecord.fetchRequest())

        // If we found an existing asset linked to the token, then merge with the record
        if let assetRecord {
            self.doMerge(vc, destRecord: assetRecord)
            // Update the sync token record after the merge to ensure the lastUpdatedAt timestamp is accurate
            _ = self.syncToken.mergeToRecord(vc: vc, destRecordId: assetRecord.syncToken?.objectID)
            return assetRecord
        }

        // Otherwise, we need to create a new recipe record
        let newAssetRecord = AssetRecord(context: vc)
        newAssetRecord.clientProps = AssetRecordClientProps(context: vc)
        self.doMerge(vc, destRecord: newAssetRecord)

        let token = self.syncToken.mergeToRecord(vc: vc, destRecordId: nil)
        newAssetRecord.setSyncToken(newToken: token)
        return newAssetRecord
    }

    public static func toCodable(fromRecord: AssetRecord?) -> CR_AssetRecord? {
        guard let fromRecord else { return nil }
        guard let fileName = fromRecord.serverFileName ?? fromRecord.clientProps?.fileName else { return nil }
        guard let syncToken = fromRecord.syncToken else { return nil }
        guard let srcServerDeviceId = fromRecord.srcServerDeviceId else { return nil }
        guard let syncToken = CR_SyncToken.toCodable(fromRecord: syncToken) else { return nil }

        // TODO: make sure a server device id always gets assigned before we try to sync assets

        return CR_AssetRecord(
            caption: fromRecord.caption,
            fileName: fileName,
            videoDuration: fromRecord.videoDuration as? Double,
            assetCreationDate: fromRecord.assetCreationDate,
            assetModificationDate: fromRecord.assetModificationDate,
            originalIdentifier: fromRecord.originalIdentifier,
            assetType: fromRecord.assetType,
            assetDescriptor: fromRecord.assetDescriptor,
            srcServerDeviceId: srcServerDeviceId,
            syncToken: syncToken,
            clientProps: .init(
                fileName: fromRecord.clientProps?.fileName,
                isClonedAsset: fromRecord.clientProps?.isClonedAsset,
                needsUpdateFromServer: fromRecord.clientProps?.needsUpdateFromServer
            )
        )
    }

    private func doMerge(_ vc: NSManagedObjectContext, destRecord: AssetRecord) {
        // We make sure that the actual image data is synchronized/downloaded/deleted correctly
        // in the caller of mergeToRecord() (SyncEngine)
        destRecord.srcServerDeviceId = self.srcServerDeviceId
        destRecord.caption = self.caption
        destRecord.assetType = self.assetType
        destRecord.assetDescriptor = self.assetDescriptor
        destRecord.serverFileName = self.fileName
        destRecord.videoDuration = self.videoDuration as? NSNumber
        destRecord.assetCreationDate = self.assetCreationDate
        destRecord.assetModificationDate = self.assetModificationDate
        destRecord.originalIdentifier = self.originalIdentifier
    }
}

extension CR_AssetRecord {
    struct CR_AssetRecordClientProps: Codable {
        public let fileName: String?
        public let isClonedAsset: Bool?
        public let needsUpdateFromServer: Bool?
    }
}
