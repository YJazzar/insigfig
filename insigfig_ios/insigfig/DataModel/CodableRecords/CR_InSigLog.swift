//
//  CR_InSigLog.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/10/24.
//

import CoreData
import Foundation

struct CR_InSigLog: CodableRecordProtocol {
    typealias DestRecord = InSigLog

    let msg: String
    let level: InSigLogLevel
    let source: String
    let timestamp: Date

    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> InSigLog {
        let newLogEntry = InSigLog(context: vc)
        self.doMerge(destRecord: newLogEntry)
        return newLogEntry
    }

    public static func toCodable(fromRecord: InSigLog?) -> CR_InSigLog? {
        guard let msg = fromRecord?.msg else { return nil }
        guard let level = fromRecord?.level else { return nil }
        guard let source = fromRecord?.source else { return nil }
        guard let timestamp = fromRecord?.timestamp else { return nil }

        return CR_InSigLog(msg: msg, level: level, source: source, timestamp: timestamp)
    }

    private func doMerge(destRecord: InSigLog) {
        destRecord.msg = self.msg
        destRecord.level = self.level
        destRecord.source = self.source
        destRecord.timestamp = self.timestamp
    }
}
