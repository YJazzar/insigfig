//
//  CodableRecords.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/28/23.
//

import CoreData
import Foundation

public protocol CodableRecordProtocol: EncodableRecordProtocol, DecodableRecordProtocol {}

public protocol EncodableRecordProtocol: Encodable {
    associatedtype DestRecord: NSManagedObject

    /// Given a Core Data record, we'll convert it to a decodable struct
    static func toCodable(fromRecord: DestRecord?) -> Self?
}

public protocol DecodableRecordProtocol: Decodable {
    associatedtype DestRecord: NSManagedObject

    /// Given the data decoded from the server, we'll convert it to a CoreData record (or fetch an existing one, and merge the new data with it)
    /// If there is a destRecord defined, then that's what will be used for the merge
    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> DestRecord
}
