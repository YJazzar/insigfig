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
            NSSortDescriptor(keyPath: \DeviceSyncState.clientDeviceId, ascending: false),
        ])
    private var deviceStateRecords: FetchedResults<DeviceSyncState>

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \RecipeRecord.syncToken?.softDeletedAt, ascending: true),
            NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false),
            NSSortDescriptor(keyPath: \RecipeRecord.title, ascending: false),
        ]
    )
    private var recipeRecords: FetchedResults<RecipeRecord>

    @FetchRequest(
        sortDescriptors: [
            NSSortDescriptor(keyPath: \CategoryRecord.syncToken?.softDeletedAt, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.descriptor, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.name, ascending: true),
        ]
    )
    private var categoryRecords: FetchedResults<CategoryRecord>

    @State private var refreshId = UUID()
    @State private var syncResponse = ""
    @State private var isSyncResponseShown = false
    @State private var isPreviewOpen = false

    func onAppear() {
        // Change the refreshId so that the lists refresh properly
        self.refreshId = UUID()
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack {
                    Text("[Recipe count: \(self.recipeRecords.count)] [Category count: \(self.categoryRecords.count)]")
                    Button("test get updates") {
                        let backgroundContext = PersistenceController.getNewBackgroundContext()
                        Task {
                            let response = await SyncActions.downloadNewServerChanges(vc: backgroundContext)
                            var result = String(describing: response)
//                            if case let .success(response) = response {
//                                result.append("\n\n deletedAt: \(prettyDate(describing: response.payload.syncTokens[0].softDeletedAt))")
//                                result.append("\n createdAt: \(prettyDate(describing: response.payload.syncTokens[0].createdAt))")
//                                result.append("\n lastSyncedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastSyncedAt))")
//                                result.append("\n lastUpdatedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastUpdatedAt))")
//                            }

                            await MainActor.run {
                                self.refreshId = UUID()
                                self.syncResponse = result
                            }
                        }
                    }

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

                    GroupBox {
                        Text(self.syncResponse)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }.toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
//                        NavigationLink {
//                            self.quickSyncPreviewView()
//                        } label: {
//                            Label("Sync", systemImage: "arrow.up.circle")
//                        }
                        Menu(
                            content: {
                                self.quickSyncPreviewButton()
                                Button("refresh", action: self.onAppear)
                                Button("Quick Sync") {
                                    let backgroundContext = PersistenceController.getNewBackgroundContext()
                                    Task {
                                        let response = await SyncActions.quickSyncRecordDeltas(vc: backgroundContext)
                                        var result = String(describing: response)
                                        if case let .success(response) = response, response.payload.syncTokens.count > 1 {
                                            result.append("\n\n deletedAt: \(prettyDate(describing: response.payload.syncTokens[0].softDeletedAt))")
                                            result.append("\n createdAt: \(prettyDate(describing: response.payload.syncTokens[0].createdAt))")
                                            result.append("\n lastSyncedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastSyncedAt))")
                                            result.append("\n lastUpdatedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastUpdatedAt))")
                                        }

                                        await MainActor.run {
                                            self.refreshId = UUID()
                                            self.syncResponse = result
                                        }
                                    }
                                }
                                Text("Menu Item 3")
                                Button("Download updates") {
                                    let backgroundContext = PersistenceController.getNewBackgroundContext()
                                    Task {
                                        let response = await SyncActions.quickSyncRecordDeltas(vc: backgroundContext)
                                        var result = String(describing: response)
                                        if case let .success(response) = response, response.payload.syncTokens.count > 1 {
                                            result.append("\n\n deletedAt: \(prettyDate(describing: response.payload.syncTokens[0].softDeletedAt))")
                                            result.append("\n createdAt: \(prettyDate(describing: response.payload.syncTokens[0].createdAt))")
                                            result.append("\n lastSyncedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastSyncedAt))")
                                            result.append("\n lastUpdatedAt: \(prettyDate(describing: response.payload.syncTokens[0].lastUpdatedAt))")
                                        }

                                        await MainActor.run {
                                            self.refreshId = UUID()
                                            self.syncResponse = result
                                        }
                                    }
                                }
                                Button("print preview") {
                                    let (content, map) = SyncActions.createSyncPacket(vc: self.viewContext)

                                    let finalString = [self.getPrettyJson(content.recipeDeltas.compactMap { $0.syncToken }), "\n\n\n", String(reflecting: map)]
                                    print(finalString.joined())
                                }
                            },
                            label: {
                                Label("Sync", systemImage: "arrow.up.circle")
                            }
                        )
                    }
                }
            }
        }
        .sheet(isPresented: self.$isPreviewOpen, content: { self.quickSyncPreviewView() })
        .sheet(isPresented: self.$isSyncResponseShown, content: { self.syncResponseView() })
        .onAppear(perform: self.onAppear)
        .navigationViewStyle(StackNavigationViewStyle())
    }

    func prettyDate(describing: Date?) -> String {
        if let date = describing {
            return DateUtils.prettyPrintDate(date)
        }
        return ""
    }

    @ViewBuilder
    func quickSyncPreviewButton() -> some View {
        Button("Preview quick sync") {
            self.isPreviewOpen = true
        }
    }

    @ViewBuilder
    func quickSyncPreviewView() -> some View {
        ScrollView {
            ScrollView(.horizontal) {
                LazyVStack {
                    GroupBox {
                        let (content, map) = SyncActions.createSyncPacket(vc: self.viewContext)
                        let finalString = [self.getPrettyJson(content), "\n\n\n", String(reflecting: map)]
//                        Text(self.getPrettyJson(content))

                        Text(finalString.joined())
                            .fixedSize()
                    }
                }
            }
        }
    }

    @ViewBuilder
    func syncResponseView() -> some View {
        ScrollView {
            ScrollView(.horizontal) {
                LazyVStack {
                    GroupBox {
                        Text(self.syncResponse)
                            .fixedSize()
                    }
                }
            }
        }
    }

    func getPrettyJson<T: Encodable>(_ value: T) -> String {
        do {
            let jsonEncoder = Server.encoder
            jsonEncoder.outputFormatting = .prettyPrinted
            let jsonData = try jsonEncoder.encode(value)
            return String(data: jsonData, encoding: .utf8) ?? "no data"
        } catch {}
        return "crashed"
    }

    @ViewBuilder
    func recipeRecordRow(_ recipe: RecipeRecord) -> some View {
//        let title = "recipe: \(recipe.title ?? "-") :: \(recipe.syncToken?.softDeletedAt == nil ? "here" : "goneeee")"
        Text(recipe.title ?? "Nil Recipe title")
    }

    @ViewBuilder
    func categoryRecordRow(_ category: CategoryRecord) -> some View {
//        let title = "cate: \(category.name ?? "-") :: \(category.syncToken?.softDeletedAt == nil ? "here" : "goneeee")"
//        Text(title)
        Text(category.name ?? "Nil category title")
    }

    // Given a list of records and a row formatter, this function will create a UI list of the syncable records
    @ViewBuilder
    private func recordListGenerator<T: SyncableRecord>(recordList: FetchedResults<T>, rowFormatter: @escaping (T) -> some View) -> some View {
        Text(recordList.first?.entity.name ?? "-")
        GroupBox {
            ForEach(recordList, id: \.objectID) { record in
                if let token = record.syncToken, token.isTokenOutOfDate() {
                    VStack(alignment: .leading) {
                        rowFormatter(record)
//                        Text("\(String(describing: token.tokenId)) - \(String(describing: token.transientId))")
                    }.strikethrough(record.isSoftDeleted())
                    Divider()
                }
            }.id(self.refreshId)
        }
    }
}

struct TnySyncView_Previews: PreviewProvider {
    static var previews: some View {
        TnySyncView()
    }
}
