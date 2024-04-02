//
//  InSigError.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

// TODO: fix all of this so it saves right

class InSigError: NSManagedObject, Decodable {
    private static var backgroundViewContext = PersistenceController.getNewBackgroundContext()

    enum CodingKeys: String, CodingKey {
        case title
        case msg
        case time
        case inner_err
        case call_stack
    }

    required convenience init(from decoder: Decoder) throws {
        // guard let context =  decoder.userInfo[CodingUserInfoKey.context!] as? NSManagedObjectContext else { fatalError("Couldn't get the decoding context. Idk what this means") }
        let context = PersistenceController.getViewContext()

        let container = try decoder.container(keyedBy: CodingKeys.self)

        let title = try container.decode(String.self, forKey: .title)
        let msg = try container.decode(String.self, forKey: .msg)
        let time = try container.decode(Date.self, forKey: .time)
        let inner_err = try container.decodeIfPresent(String.self, forKey: .inner_err) ?? ""
        let call_stack = try container.decodeIfPresent([String].self, forKey: .call_stack)

        // If we were all able to get all the properties off the JSON, then create the instance
        self.init(title: title, msg: msg, time: time, inner_err: inner_err, call_stack: call_stack)
    }

    required convenience init(
        title: String,
        msg: String,
        time: Date = Date.now,
        inner_err: String = "",
        call_stack: [String]? = nil,
        context oldContext: NSManagedObjectContext? = PersistenceController.getViewContext())
    {
        let context: NSManagedObjectContext? = nil

        guard let entity = NSEntityDescription.entity(forEntityName: "InSigError", in: InSigError.backgroundViewContext) else {
            fatalError("Couldn't get the entity before decoding the object")
        }

        self.init(entity: entity, insertInto: context)
        self.title = title
        self.msg = msg
        self.time = time
        self.call_stack = call_stack ?? Thread.callStackSymbols
        self.inner_err = inner_err

        // make sure to save your data once decoding is complete
//        do {
//            if context?.hasChanges {
//                try context.save()
//            }
//        } catch {
//            print("Couldn't save the InSigfigError object. Error details: \(error)")
//        }
    }
}

extension CodingUserInfoKey {
    static let context = CodingUserInfoKey(rawValue: "context")
}
