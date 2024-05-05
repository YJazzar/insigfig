//
//  InSigError.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

struct InSigError: Encodable, Decodable {
    private static let logger = LoggerFactory("InSigError")

    let title: String
    let msg: String
    let time: Date
    let inner_err: String?
    let call_stack: [String]?

    @CodableIgnored
    var objectID: NSManagedObjectID?

    static func create(
        vc: NSManagedObjectContext? = nil,
        title: String,
        msg: String,
        time: Date = Date.now,
        inner_err: String? = nil,
        call_stack: [String]? = nil) -> InSigError
    {
        let context = vc ?? LoggingPersistenceContext.getInstance().viewContext

        let objectID = context.performAndWait {
            let newError = Persistent_InSigError(context: context)
            newError.title = title
            newError.msg = msg
            newError.time = time
            newError.call_stack = call_stack ?? Thread.callStackSymbols
            newError.inner_err = inner_err
            CoreDataUtils.safeSaveChanges(context)
            return newError.objectID
        }

        return InSigError(
            title: title,
            msg: msg,
            time: time,
            inner_err: inner_err,
            call_stack: call_stack,
            objectID: objectID)
    }

    static func tryDecodeError(from data: Data) -> InSigError? {
        return try? ServerConnection.createDecoder().decode(InSigError.self, from: data)
    }

    private init(
        title: String,
        msg: String,
        time: Date? = nil,
        inner_err: String? = nil,
        call_stack: [String]? = nil,
        objectID: NSManagedObjectID? = nil)
    {
        self.title = title
        self.msg = msg
        self.time = time ?? Date.now
        self.inner_err = inner_err
        self.call_stack = call_stack
        self.objectID = objectID

        InSigError.logger.error("New error created: \(title)")
    }
}

// This is the inner CoreData tracked object
public extension Persistent_InSigError {
    @nonobjc class func fetchSortedErrors() -> NSFetchRequest<Persistent_InSigError> {
        let request = NSFetchRequest<Persistent_InSigError>(entityName: "Persistent_InSigError")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Persistent_InSigError.time, ascending: false)]
        return request
    }
}
