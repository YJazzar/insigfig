//
//  InSigError.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

// TODO: fix all of this so it saves right

public extension InSigError {
    @nonobjc class func fetchSortedErrors() -> NSFetchRequest<InSigError> {
        let request = NSFetchRequest<InSigError>(entityName: "InSigError")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \InSigError.time, ascending: false)]
        return request
    }

    static func create(
        vc: NSManagedObjectContext? = nil,
        title: String,
        msg: String,
        time: Date = Date.now,
        inner_err: String? = nil,
        call_stack: [String]? = nil) -> InSigError
    {
        let context = vc ?? LoggingPersistenceContext.getInstance().viewContext
        
        let newError = InSigError(context: context)
        newError.title = title
        newError.msg = msg
        newError.time = time
        newError.call_stack = call_stack ?? Thread.callStackSymbols
        newError.inner_err = inner_err

        CoreDataUtils.safeSaveChanges(context)

        return newError
    }
}

extension CodingUserInfoKey {
    static let context = CodingUserInfoKey(rawValue: "context")
}
