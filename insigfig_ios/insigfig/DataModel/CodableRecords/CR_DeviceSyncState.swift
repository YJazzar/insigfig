//
//  DeviceSyncState.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/28/23.
//

import CoreData
import Foundation

public struct CR_DeviceSyncState: CodableRecordProtocol {
    public typealias DestRecord = DeviceSyncState

    var clientDeviceId: UUID
    var serverDeviceId: UUID?
    var lastSyncedAt: Date

    public func mergeToRecord(vc: NSManagedObjectContext, destRecord: NSManagedObjectID?) -> DestRecord {
        guard let deviceState: DeviceSyncState = CoreDataUtils.loadRecord(vc, using: deviceObjectId)
        let existingRecord = destRecord ?? DeviceSyncState.getOrCreateDeviceState(vc: vc)

        // Assert that the client and server IDs are what we expect them to.
        // DeviceSyncState is special in that there is only one record for each device
        // If these asserts fail, then there is likely a bug
        assert(existingRecord.clientDeviceId == self.clientDeviceId, "The Client Device ID were currently decoding does not match what the device has stored")
        if self.serverDeviceId != nil, existingRecord.serverDeviceId != nil {
            // assert(self.serverDeviceId == existingRecord.serverDeviceId, "The Server Device ID were currently decoding does not match what the device has stored")
        }

        // Update the record using the data we received from the server
        existingRecord.serverDeviceId = self.serverDeviceId
        existingRecord.lastSyncedAt = self.lastSyncedAt

        return existingRecord
    }

    public static func toCodable(fromRecord: DeviceSyncState?) -> CR_DeviceSyncState? {
        guard let fromRecord else { return nil }
        assert(fromRecord.clientDeviceId != nil, "Client ID should never be null")

        return CR_DeviceSyncState(
            clientDeviceId: fromRecord.clientDeviceId!,
            serverDeviceId: fromRecord.serverDeviceId,
            lastSyncedAt: fromRecord.lastSyncedAt ?? Date.distantPast
        )
    }
}
