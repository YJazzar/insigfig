//
//  SyncContextInfo.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//

import CoreData
import Foundation

class SyncContextInfo: ObservableObject {
    public var mainObjectContext: NSManagedObjectContext

    @Published private(set) var isSyncInProgress: Bool

    init(mainObjectContext: NSManagedObjectContext) {
        self.mainObjectContext = mainObjectContext
        self.isSyncInProgress = false
    }

    public func sendChangesToServer() {
        let backgroundContext = PersistenceController.getNewBackgroundContext()
        Task {
            let response = await SyncActions.quickSyncRecordDeltas(backgroundContext: backgroundContext)
            var result = String(describing: response)

//                                await MainActor.run {
            self.viewData.resortRecipes(recipes: self.recipes)
//                                }
        }
    }
}

// MARK: Helper extensions
extension SyncContextInfo {
    private static func saveChanges(vc: NSManagedObjectContext) {
        do {
            try vc.save()
        } catch {
            _ = InSigError(
                title: "Failed to save the new sync tokens",
                msg: "We tried to merge the server sync tokens with client ones, but core data refused to save things",
                inner_err: String(describing: error.localizedDescription)
            )
        }
        print("finished saving")
        print("has changes: \(vc.hasChanges)")
    }
}
