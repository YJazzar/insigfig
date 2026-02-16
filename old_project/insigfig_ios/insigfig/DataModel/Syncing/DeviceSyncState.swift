//
//  DeviceSyncState.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/14/23.
//

import CoreData
import Foundation

public extension DeviceSyncState {
    static func getOrCreateDeviceState(vc: NSManagedObjectContext) -> DeviceSyncState {
        let possibleRecords = CoreDataUtils.wrappedFetchRequest(vc, fetchRequest: DeviceSyncState.fetchRequest())
        assert(possibleRecords.count == 0 || possibleRecords.count == 1)

        // We found an existing record
        if let deviceState = possibleRecords.first {
            return deviceState
        }

        // Otherwise, we should create our own
        let deviceState = DeviceSyncState(context: vc)
        deviceState.clientDeviceId = UUID()
        deviceState.fetchAllDataFromServer = true
        return deviceState
    }
}
