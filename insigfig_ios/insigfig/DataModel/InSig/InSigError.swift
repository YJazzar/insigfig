//
//  InSigError.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import CoreData
import Foundation

class InSigError: NSManagedObject, Decodable {
    static let persistenceContext = PersistenceController.shared.container.viewContext

    enum CodingKeys: String, CodingKey {
        case title
        case msg
        case time
        case inner_err
        case call_stack
    }

    required convenience init(from decoder: Decoder) throws {
        let context = InSigError.persistenceContext // gaurd let context =  decoder.userInfo[CodingUserInfoKey.context!] as? NSManagedObjectContext else { fatalError("Couldn't get the decoding context. Idk what this means") }
        guard let entity = NSEntityDescription.entity(forEntityName: "InSigError", in: context) else { fatalError("Couldn't get the entity before decoding the object") }

        self.init(entity: entity, insertInto: context)

        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try container.decode(String.self, forKey: .title)
        self.msg = try container.decode(String.self, forKey: .msg)
        self.time = try container.decode(Date.self, forKey: .time)
        self.inner_err = try container.decodeIfPresent(String.self, forKey: .inner_err)
        self.call_stack = try container.decodeIfPresent([String].self, forKey: .call_stack)

        // make sure to save your data once decoding is complete
        if context.hasChanges {
            try context.save()
        }
    }

    required convenience init(title: String, msg: String, inner_err: String = "", context: NSManagedObjectContext = InSigError.persistenceContext) {
        guard let entity = NSEntityDescription.entity(forEntityName: "InSigError", in: context) else { fatalError("Couldn't get the entity before decoding the object") }

        self.init(entity: entity, insertInto: context)

        self.title = title
        self.msg = msg
        self.time = Date.now
        self.call_stack = Thread.callStackSymbols
        self.inner_err = inner_err

        if self.title == nil || self.msg == nil {
            print("here boss")
        }

        // make sure to save your data once decoding is complete
        do {
            if context.hasChanges {
                try context.save()
            }
        } catch {
            print("Couldn't save the InSigfigError object. Error details: \(error)")
        }
    }
}

extension CodingUserInfoKey {
    static let context = CodingUserInfoKey(rawValue: "context")
}
