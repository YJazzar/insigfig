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
