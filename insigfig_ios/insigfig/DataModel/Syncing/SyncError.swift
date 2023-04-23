//
//  SyncError.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import Foundation

public enum SyncError: Error {
    case illegalDeleteAttempt(String)
}
