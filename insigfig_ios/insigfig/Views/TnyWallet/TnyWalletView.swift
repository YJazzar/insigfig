//
//  TnyWalletView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import CoreData
import SwiftUI
struct TnyWalletView: View {
    @EnvironmentObject var inSigSession: InSigSession
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(sortDescriptors: [SortDescriptor(\.date, order: .forward)])
    private var allTransactions: FetchedResults<MoneyTransactionRecord>

    var body: some View {
        NavigationStack {
            VStack {
                List {
                    ForEach(self.allTransactions, id: \.self) { transaction in
                        self.TransactionRowView(transaction)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Generate random one") {
                            let trx = MoneyTransactionRecord(context: self.viewContext)
                            trx.category = nil
                            trx.amountChange = 100
                            CoreDataUtils.safeSaveChanges(self.viewContext)
                        }

                        // Creates a new recipe
                        NavigationLink {
                            // I need to wrap this in a lazy view, otherwise the init() function will run every time the link is created
                            NavigationLazyView(TransactionEditorView(viewContext: self.viewContext, transaction: nil))
                        } label: {
                            Image(systemName: "plus")
                            Text("New transaction")
                        }
                    } label: {
                        Label("", systemImage: "ellipsis.circle")
                            .foregroundStyle(.tint)
                            .symbolRenderingMode(.hierarchical)
                    }
                }
            }
        }
//        .navigationViewStyle(StackNavigationViewStyle())
    }

    @ViewBuilder
    private func TransactionRowView(_ transaction: MoneyTransactionRecord) -> some View {
        // Creates a new recipe
        NavigationLink {
            // I need to wrap this in a lazy view, otherwise the init() function will run every time the link is created
            NavigationLazyView(TransactionEditorView(viewContext: self.viewContext, transaction: transaction))
        } label: {
            HStack(alignment: .label) {
                if let title = transaction.title, title != "" {
                    Text(title)
                } else if let category = transaction.category {
                    Text("\(category.name ?? "-")")
                }

                Spacer()

                // Date portion of the row
                if let date = transaction.date {
                    Text(DateUtils.compactPrettyPrintDate(date))
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }

                // The amount portion of the row
                if let amountChange = transaction.amountChange {
                    Text(amountChange as Decimal, format: .currency(code: "USD"))
                        .foregroundStyle(self.amountForegroundColor(amountChange as Decimal))
                }
            }
        }
    }

    private func amountForegroundColor(_ amountChange: Decimal) -> Color {
        if amountChange < 0 {
            return .red
        }

        return .blue
    }
}

struct NavigationLazyView<Content: View>: View {
    let build: () -> Content
    init(_ build: @autoclosure @escaping () -> Content) {
        self.build = build
    }

    var body: Content {
        build()
    }
}

#Preview {
    TnyWalletView()
}
