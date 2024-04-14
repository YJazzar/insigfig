//
//  TnySyncView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/23/23.
//

import SwiftUI

struct TnySyncView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var syncEngine: SyncEngine
    @EnvironmentObject var userState: UserInfo

    @FetchRequest(
        entity: DeviceSyncState.entity(),
        sortDescriptors: [
            NSSortDescriptor(keyPath: \DeviceSyncState.clientDeviceId, ascending: false),
        ]
    )
    private var deviceStateRecords: FetchedResults<DeviceSyncState>

    @FetchRequest(
        entity: RecipeRecord.entity(),
        sortDescriptors: [
            NSSortDescriptor(keyPath: \RecipeRecord.syncToken?.softDeletedAt, ascending: true),
            NSSortDescriptor(keyPath: \RecipeRecord.category?.name, ascending: false),
            NSSortDescriptor(keyPath: \RecipeRecord.title, ascending: false),
        ]
    )
    private var recipeRecords: FetchedResults<RecipeRecord>

    @FetchRequest(
        entity: CategoryRecord.entity(),
        sortDescriptors: [
            NSSortDescriptor(keyPath: \CategoryRecord.syncToken?.softDeletedAt, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.descriptor, ascending: true),
            NSSortDescriptor(keyPath: \CategoryRecord.name, ascending: true),
        ]
    )
    private var categoryRecords: FetchedResults<CategoryRecord>

    @FetchRequest(
        entity: AssetRecord.entity(),
        sortDescriptors: [
            NSSortDescriptor(keyPath: \AssetRecord.syncToken?.softDeletedAt, ascending: true),
            NSSortDescriptor(keyPath: \AssetRecord.syncToken?.createdAt, ascending: true),
        ]
    )
    private var assetRecords: FetchedResults<AssetRecord>

    @State private var refreshId = UUID()
    @State private var syncResponse = ""
    @State private var isSyncResponseShown = false
    @State private var isPreviewOpen = false
    @State private var previewContent: String = ""

    func onAppear() {
        // Change the refreshId so that the lists refresh properly
        self.refreshId = UUID()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack {
                    self.showConnectionState()

                    Text("[Recipe count: \(self.recipeRecords.count)]")
                    Text("[Category count: \(self.categoryRecords.count)]")
                    Text("[Assets count: \(self.assetRecords.count)]")

                    Button("test get updates") {
                        Task {
                            let response = await self.syncEngine.requestUpdatesFromServer(.all)
                            let result = String(describing: response)
                            await MainActor.run {
                                self.refreshId = UUID()
                                self.syncResponse = result
                            }
                        }
                    }

                    SyncableRecordSection<CR_DeviceSyncState>(
                        title: "Device",
                        fetchedRecords: self.deviceStateRecords,
                        nameKeyPath: \.clientDeviceId
                    )

                    SyncableRecordSection<CR_RecipeRecord>(
                        title: "Recipes",
                        fetchedRecords: self.recipeRecords,
                        nameKeyPath: \.title
                    )

                    SyncableRecordSection<CR_CategoryRecord>(
                        title: "Categories",
                        fetchedRecords: self.categoryRecords,
                        nameKeyPath: \.name
                    )

                    SyncableRecordSection<CR_AssetRecord>(
                        title: "Assets",
                        fetchedRecords: self.assetRecords,
                        nameKeyPath: \.fileName
                    )
                }
                .navigationDestination(for: InSigFigNavDests.self, destination: InSigFigNavigator.viewToNavigate)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu(
                            content: {
                                self.quickSyncPreviewButton()
                                Button("refresh", action: self.onAppear)
                                Button("Quick Sync") {
                                    Task {
                                        let response = await self.syncEngine.sendChangesToServer(.all)
//                                        var result = String(describing: response)
//                                        if case let .success(response) = response, response.payload.syncTokens.count > 1 {
//                                            result.append("\n\n deletedAt: \(self.prettyDate(describing: response.payload.syncTokens[0].softDeletedAt))")
//                                            result.append("\n createdAt: \(self.prettyDate(describing: response.payload.syncTokens[0].createdAt))")
//                                            result.append("\n lastSyncedAt: \(self.prettyDate(describing: response.payload.syncTokens[0].lastSyncedAt))")
//                                            result.append("\n lastUpdatedAt: \(self.prettyDate(describing: response.payload.syncTokens[0].lastUpdatedAt))")
//                                        }

                                        Task { @MainActor in
                                            self.refreshId = UUID()
//                                            self.syncResponse = result
                                        }
                                    }
                                }
//                                    Button("print preview") {
//                                        let (content, map) = SyncActions.createSyncPacket(vc: self.viewContext)
//
//                                        let finalString = [self.getPrettyJson(content.recipeDeltas.compactMap { $0.syncToken }), "\n\n\n", String(reflecting: map)]
//                                        print(finalString.joined())
//                                    }
                            },
                            label: {
                                Label("Sync", systemImage: "arrow.up.circle")
                            }
                        )
                    }
                }
            }
        }
        .onAppear(perform: self.onAppear)
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    func showConnectionState() -> some View {
        HStack {
            Button {
                print("should recheck")
                self.userState.recheckLoginStatus()
            } label: {
                Image(systemName: "repeat")
            }.padding()

            Text("Connection: \(self.userState.status.getText())")
                .foregroundColor(self.userState.status.getColor())

            Spacer()
        }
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
    func recordPreview() -> some View {
        ScrollView {
            ScrollView(.horizontal) {
                LazyVStack {
                    GroupBox {
//                        Text("is this really needed?")
//                        let (content, map) = syncEngine. SyncActions.createSyncPacket(vc: self.viewContext)
//                        let finalString = [self.getPrettyJson(content), "\n\n\n", String(reflecting: map)]
//                        Text(self.getPrettyJson(content))
//
//                        Text(finalString.joined())
//                            .fixedSize()
                        Text(self.previewContent)
                            .fixedSize()
                    }
                }
            }
        }
    }

    @ViewBuilder
    func recipeRecordRow(_ recipe: RecipeRecord) -> some View {
//        NavigationLink(value: InSigFigNavDests.recipeViewer(recipe: recipe)) {
        RecipeLinkView(recipe: recipe, onShouldRefresh: self.onAppear)
//        }
    }

    @ViewBuilder
    func categoryRecordRow(_ category: CategoryRecord) -> some View {}

    @ViewBuilder
    func assetRecordRow(_ asset: AssetRecord) -> some View {
        // Imitates a group box, but with less padding
        HStack(alignment: .center) {
            Spacer()
            VStack(alignment: .leading) {
                Text(asset.fileName ?? asset.originalIdentifier ?? "Nil filename and originalIdentifier")
            }
            Spacer()
        }
        .padding([.top, .bottom], 5)
        .background(Color(.systemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct TnySyncView_Previews: PreviewProvider {
    static var previews: some View {
        let instance = InSigfigPersistenceController.mockPreviewData()
        return TnySyncView()
            .addMockEnvObjects()
    }
}
