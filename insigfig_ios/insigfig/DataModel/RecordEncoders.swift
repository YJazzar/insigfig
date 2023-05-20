//
//  RecordEncoding.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/9/23.
//

import Foundation

extension DeviceSyncState: Encodable {
    enum CodingKeys: String, CodingKey {
        case clientDeviceId
        case serverDeviceId
        case lastSyncedAt
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.clientDeviceId, forKey: .clientDeviceId)
        try container.encode(self.serverDeviceId, forKey: .serverDeviceId)
        try container.encode(self.lastSyncedAt, forKey: .lastSyncedAt)
    }
}

extension SyncToken: Encodable {
    enum CodingKeys: String, CodingKey {
        case lastUpdatedAt
        case softDeletedAt
        case hardDeletedAt
        case createdAt
        case lastSyncedAt
        case id
        case syncStatus
        case tokenId
    }

    var transientId: URL {
        self.objectID.uriRepresentation()
    }

    func getTokenRef() -> SyncTokenRef {
        return SyncTokenRef(
            tokenId: self.tokenId,
            transientId: self.transientId)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.lastUpdatedAt, forKey: .lastUpdatedAt)
        try container.encode(self.softDeletedAt, forKey: .softDeletedAt)
        try container.encode(self.hardDeletedAt, forKey: .hardDeletedAt)
        try container.encode(self.createdAt, forKey: .createdAt)
        try container.encode(self.lastSyncedAt, forKey: .lastSyncedAt)
        try container.encode(self.syncStatus.rawValue, forKey: .syncStatus)
        try container.encode(self.getTokenRef(), forKey: .id)
    }
}

extension CategoryRecord: Encodable {
    enum CodingKeys: String, CodingKey {
        case name
        case descriptor
        case syncToken
    }

    // TODO: add thumbnail stuffs

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.name, forKey: .name)
        try container.encode(self.descriptor, forKey: .descriptor)
        try container.encode(self.syncToken, forKey: .syncToken)
    }
}

extension RecipeRecord: Encodable {
    enum CodingKeys: String, CodingKey {
        case title
        case category
        case ingredients
        case sections
        case syncToken
    }

    // TODO: add thumbnail stuffs

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.category?.syncToken?.getTokenRef(), forKey: .category)
        try container.encode(self.ingredients?.array as? [Ingredient] ?? [], forKey: .ingredients)
        try container.encode(self.sections?.array as? [RecipeSection] ?? [], forKey: .sections)
        try container.encode(self.syncToken, forKey: .syncToken)
    }
}

extension Ingredient: Encodable {
    enum CodingKeys: String, CodingKey {
        case amount
        case category
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.amount, forKey: .amount)
        try container.encode(self.category?.syncToken?.getTokenRef(), forKey: .category)
    }
}

extension RecipeSection: Encodable {
    enum CodingKeys: String, CodingKey {
        case title
        case steps
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.steps?.array as? [RecipeStep] ?? [], forKey: .steps)
    }
}

extension RecipeStep: Encodable {
    enum CodingKeys: String, CodingKey {
        case instruction
        case steps
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.instruction, forKey: .instruction)
    }
}

extension TnyByteAsset: Encodable {
    enum CodingKeys: String, CodingKey {
        case fileName
        case type
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.fileName, forKey: .fileName)
        try container.encode(self.type.rawValue, forKey: .type)
    }
}
