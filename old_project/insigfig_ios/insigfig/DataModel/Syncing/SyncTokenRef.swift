//
//  SyncTokenRef.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/20/23.
//

import Foundation

public struct SyncTokenRef: Decodable, Encodable {
    var tokenId: UUID?
    var transientId: String?
}
