//
//  ServerTypes.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Foundation

struct InSigSuccess: Decodable {
    let msg: String
    let time: String
}

struct InSigError: Error, Decodable {
    let error_msg: String
    let time: String
    let call_stack: [String]

    init(_ msg: String) {
        self.error_msg = msg
        self.time = DateUtils.getDateAsStr(Date.now)
        self.call_stack = Thread.callStackSymbols
    }
}
