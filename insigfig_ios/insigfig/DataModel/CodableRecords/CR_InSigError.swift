//
//  CR_InSigErr.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/10/24.
//

import CoreData
import Foundation

struct CR_InSigError: CodableRecordProtocol {
    typealias DestRecord = InSigError

    let title: String
    let msg: String
    let time: Date
    let inner_err: String?
    let call_stack: [String]?

    func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> InSigError {
        return InSigError.create(
            vc: vc,
            title: self.title,
            msg: self.msg,
            time: self.time,
            inner_err: self.inner_err,
            call_stack: self.call_stack)
    }

    public static func toCodable(fromRecord: InSigError?) -> CR_InSigError? {
        guard let title = fromRecord?.title else { return nil }
        guard let msg = fromRecord?.msg else { return nil }
        guard let time = fromRecord?.time else { return nil }

        return CR_InSigError(
            title: title,
            msg: msg,
            time: time,
            inner_err: fromRecord?.inner_err,
            call_stack: fromRecord?.call_stack)
    }
}
