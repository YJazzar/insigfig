//
//  ServerTypes.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import CoreData
import Foundation

enum InSigResult {
    case success(InSigSuccess)
    case failure(InSigError)
}

struct InSigSuccess: Decodable {
    let msg: String
    let time: String
}

struct InSigErrorType: Error, Decodable {
    let title: String
    let msg: String
    let time: String
    let inner_err: String
    let call_stack: [String]

    init(_ title: String, _ msg: String) {
        self.title = title
        self.msg = msg
        self.time = DateUtils.getDateAsStr(Date.now)
        self.call_stack = Thread.callStackSymbols
        self.inner_err = ""
    }
}

class InSigError: NSManagedObject, Decodable {
    enum CodingKeys: String, CodingKey {
        case title
        case msg
        case time
        case inner_err
        case call_stack
    }

    required convenience init(from decoder: Decoder) throws {
        guard let context = decoder.userInfo[CodingUserInfoKey.context!] as? NSManagedObjectContext else { fatalError("Couldn't get the decoding context. Idk what this means") }
        guard let entity = NSEntityDescription.entity(forEntityName: "InSigError", in: context) else { fatalError("Couldn't get the entity before decoding the object") }

        self.init(entity: entity, insertInto: context)

        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.msg = try container.decodeIfPresent(String.self, forKey: .msg)
        self.time = try container.decodeIfPresent(Date.self, forKey: .time)
        self.inner_err = try container.decodeIfPresent(String.self, forKey: .inner_err)
        self.call_stack = try container.decodeIfPresent([String].self, forKey: .call_stack)

        // make sure to save your data once decoding is complete
        try context.save()
    }

    required convenience init(_ title: String, _ msg: String) {
        let context = PersistenceController.shared.container.viewContext
        guard let entity = NSEntityDescription.entity(forEntityName: "InSigError", in: context) else { fatalError("Couldn't get the entity before decoding the object") }

        self.init(entity: entity, insertInto: context)

        self.title = title
        self.msg = msg
        self.time = Date.now
        self.call_stack = Thread.callStackSymbols
        self.inner_err = ""

        // make sure to save your data once decoding is complete
        do {
            try context.save()
        } catch {
            print("Couldn't save the InSigfigError object")
        }
    }

//    static func decode(_ data: Data) throws {
//        let context = PersistenceController.shared.container.newBackgroundContext()
//        let decoder = JSONDecoder()
//        decoder.userInfo[.context!] = context
//
//        // we'll get the value from another context using a fetch request later...
//        _ = try decoder.decode(InSigError.self, from: data)
//
//        // make sure to save your data once decoding is complete
//        try context.save()
//    }
}

extension CodingUserInfoKey {
    static let context = CodingUserInfoKey(rawValue: "context")
}
