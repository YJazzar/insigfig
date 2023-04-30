//
//  InSigSuccess.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import Foundation

struct InSigSuccess<PayloadType: Decodable>: Decodable {
    let payload: PayloadType
    let time: String
}
