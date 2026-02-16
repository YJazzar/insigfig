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

    // This should only be set to true if we need the server to send back record updates for things
    // that happened because of this device. For example:
    //  1. Device connects to env, sends some recipe and asset records to server
    //  2. Device switches to different env, deletes all local records
    //  3. Device connects back to the first record, it should now get a copy of all the previous
    //      records that the device created in #1
    var fetchAllRecordsSinceLastSyncedAt: Bool

    public func mergeToRecord(vc: NSManagedObjectContext, destRecordId: NSManagedObjectID?) -> DestRecord {
        let deviceState: DeviceSyncState? = CoreDataUtils.loadRecord(vc, using: destRecordId)
        let existingRecord = deviceState ?? DeviceSyncState.getOrCreateDeviceState(vc: vc)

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
            lastSyncedAt: fromRecord.lastSyncedAt ?? Date.distantPast,
            fetchAllRecordsSinceLastSyncedAt: fromRecord.fetchAllDataFromServer
        )
    }
}
