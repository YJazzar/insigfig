//
//  SyncableRecordSection.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/9/24.
//

import CoreData
import SwiftUI

struct SyncableRecordSection<CodableRecord: CodableRecordProtocol>: View {
    typealias TypedSyncableRecord = CodableRecord.DestRecord

    var title: String
    var fetchedRecords: FetchedResults<TypedSyncableRecord>
    var nameKeyPath: PartialKeyPath<TypedSyncableRecord>

    var body: some View {
        HStack {
            Text(self.title)
            Spacer()
        }

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
            ForEach(self.fetchedRecords, id: \.objectID) { record in
                NavigationLink(destination: {
                    self.codableRecordPreview(record: record)
                }, label: {
                    if let syncRecord = record as? SyncableRecord,
                       let token = syncRecord.syncToken
                    {
                        Group {
                            if token.isTokenOutOfDate() {
                                self.styledRecordName(record)
                                    .foregroundStyle(.orange)
                            }
                            else {
                                self.styledRecordName(record)
                            }
                        }
                        .strikethrough(syncRecord.isSoftDeleted())
                    }

                    else {
                        self.styledRecordName(record)
                            .foregroundStyle(.gray)
                    }
                })
            }
        }
    }

    @ViewBuilder
    private func styledRecordName(_ record: TypedSyncableRecord) -> some View {
        // Imitates a group box, but with less padding
        HStack(alignment: .center) {
            Spacer()
            VStack(alignment: .leading) {
                Text(record[keyPath: self.nameKeyPath] as? String ?? "nil name")
            }
            Spacer()
        }
        .padding([.top, .bottom], 5)
        .background(Color(.systemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // Given a list of records and a row formatter, this function will create a UI list of the syncable records
    @ViewBuilder
    private func codableRecordPreview(record: CodableRecord.DestRecord) -> some View {
        let jsonData = CodableRecord.toCodable(fromRecord: record)?.getPrettyJson() ?? "Could not convert the record into a Codable Record"

        Group {
            ScrollView {
                ScrollView(.horizontal) {
                    LazyVStack {
                        GroupBox {
                            Text(jsonData)
                                .fixedSize()
                                .monospaced()
                                .font(.caption)
                        }
                    }
                }
            }
        }
    }
}

// #Preview {
//    SyncableRecordSection()
// }
