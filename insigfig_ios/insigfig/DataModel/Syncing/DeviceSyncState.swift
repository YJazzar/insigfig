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
        let possibleRecords = DeviceSyncState.fetchAllEntityRecords(vc)
        assert(possibleRecords.count == 0 || possibleRecords.count == 1)

        // We found an existing record
        if let deviceState = possibleRecords.first {
            return deviceState
        }

        // Otherwise, we should create our own
        let deviceState = DeviceSyncState(context: vc)
        deviceState.clientDeviceId = UUID()
        return deviceState
    }

    private static func fetchAllEntityRecords(_ vc: NSManagedObjectContext) -> [DeviceSyncState] {
        do {
            // Perform Fetch Request
            let allObjects = try vc.fetch(DeviceSyncState.fetchRequest())
            return allObjects
        } catch {
            _ = InSigError(
                title: "Unable to fetch DeviceSyncState from CoreData",
                msg: "We tried to fetch some records in DeviceSyncState.fetchAllEntityRecords (probably during a sync), but for some reason failed",
                inner_err: String(describing: error),
                context: vc
            )
        }
        return []
    }

    func updateFromServerDeviceState(serverDeviceStatus: ServerDeviceSyncState) {
        self.clientDeviceId = serverDeviceStatus.clientDeviceId
        self.serverDeviceId = serverDeviceStatus.serverDeviceId
        self.lastSyncedAt = serverDeviceStatus.lastSyncedAt
    }
}
