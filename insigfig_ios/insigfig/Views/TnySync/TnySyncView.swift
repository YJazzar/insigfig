//
//  TnySyncView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import SwiftUI

struct TnySyncView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \RecipeRecord.syncToken?.deletedAt, ascending: true),
            NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false),
            NSSortDescriptor(keyPath: \RecipeRecord.title, ascending: false),
        ]
    )
    private var recipeRecords: FetchedResults<RecipeRecord>

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \CategoryRecord.syncToken?.deletedAt, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.descriptor, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.name, ascending: true),
        ]
    )
    private var categoryRecords: FetchedResults<CategoryRecord>

//    @FetchRequest(
//        sortDescriptors: [
//            NSSortDescriptor(keyPath: \TnyByteAsset.syncToken?.deletedAt, ascending: true),
//            NSSortDescriptor(keyPath: \TnyByteAsset.type, ascending: true),
//            NSSortDescriptor(keyPath: \TnyByteAsset.fileName, ascending: true),
//        ]
//    )
//    private var tnyByteAssetRecords: FetchedResults<TnyByteAsset>

    @State private var refreshId = UUID()

    func onAppear() {
        // Change the refreshId so that the lists refresh properly
        self.refreshId = UUID()
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack {
                    Text("thingy \(self.recipeRecords.count) - \(self.categoryRecords.count)")
                    // Create the list of recipes
                    self.recordListGenerator(
                        recordList: self.recipeRecords,
                        rowFormatter: self.recipeRecordRow
                    )

                    Spacer()

                    // Create the list of categories
                    self.recordListGenerator(
                        recordList: self.categoryRecords,
                        rowFormatter: self.categoryRecordRow
                    )
                }.toolbar {
                    ToolbarItem {
                        Button("Sync All") {
                            SyncActions.syncAllRecords(vc: self.viewContext)
                            self.refreshId = UUID()
                        }
                    }
                }
            }
        }

        .onAppear(perform: self.onAppear)
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    func recipeRecordRow(_ recipe: RecipeRecord) -> some View {
        let title = "recipe: \(recipe.title ?? "-") :: \(recipe.syncToken?.deletedAt == nil ? "here" : "goneeee")"
        Text(title)
    }

    @ViewBuilder
    func categoryRecordRow(_ category: CategoryRecord) -> some View {
        let title = "cate: \(category.name ?? "-") :: \(category.syncToken?.deletedAt == nil ? "here" : "goneeee")"
        Text(title)
    }

    // Given a list of records and a row formatter, this function will create a UI list of the syncable records
    @ViewBuilder
    private func recordListGenerator<T: SyncableRecord>(recordList: FetchedResults<T>, rowFormatter: @escaping (T) -> some View) -> some View {
        ForEach(recordList, id: \.objectID) { record in
            if let token = record.syncToken, SyncActions.isRecordOutOfSync(token: token) {
                VStack {
                    rowFormatter(record)
                }.strikethrough(record.isSoftDeleted())
            }
        }.id(self.refreshId)
    }
}

struct TnySyncView_Previews: PreviewProvider {
    static var previews: some View {
        TnySyncView()
    }
}
