//
//  InSigResult.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 1/8/23.
//

import Foundation

enum InSigResult<PayloadType: Decodable> {
    case success(InSigSuccess<PayloadType>)
    case failure(InSigError)
}

enum InSigResultNoSuccessWrapper<PayloadType: Decodable> {
    case success(PayloadType)
    case failure(InSigError)
}
