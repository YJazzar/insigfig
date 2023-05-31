//
//  CodableRecords.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/28/23.
//

import CoreData
import Foundation

public protocol CodableRecordProtocol: Encodable, Decodable {
    associatedtype DestRecord: NSManagedObject

    /// Given the data decoded from the server, we'll convert it to a CoreData record (or fetch an existing one, and merge the new data with it)
    /// If there is a destRecord defined, then that's what will be used for the merge
    func mergeToRecord(vc: NSManagedObjectContext, destRecord: DestRecord?) -> DestRecord

    /// Given a Core Data record, we'll convert it to a decodable struct
    static func toCodable(fromRecord: DestRecord?) -> Self?
}

/// A class that contains record reflections that can be used to encode and decode them as necessary
struct CodableRecords {}
