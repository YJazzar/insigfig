//
//  PhotosSyncer.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/29/24.
//

import CoreData
import Foundation

/// All the public functions that views are expected to call into
class PhotosSyncPlanner {
    public static func addAffectedRecords(vc: NSManagedObjectContext, syncPlan: inout SyncPlan) {
        getPhotosAssets(vc, &syncPlan)
    }

    /// Processes all the new AssetRecords created on the device and sends them to the server
    private static func getPhotosAssets(_ vc: NSManagedObjectContext, _ syncPlan: inout SyncPlan) {
        let fetchRequest = AssetRecord.fetchRequest()
        fetchRequest.predicate = NSPredicate(
            format: "rawAssetDescriptor == %@",
            AssetRecordDescriptor.photosAsset.rawValue
        )

        let allAssets = CoreDataUtils.wrappedFetchRequest(fetchRequest: fetchRequest, vc: vc)

        for assetToSync in allAssets {
            guard let syncToken = assetToSync.syncToken else { continue }
            guard syncToken.isTokenOutOfDate() else { continue }
            syncPlan.assetSet.insert(assetToSync)
        }
    }
}
