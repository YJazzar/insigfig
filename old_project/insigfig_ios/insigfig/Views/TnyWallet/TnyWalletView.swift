//
//  TnyWalletView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import Charts
import CoreData
import SwiftUI

struct TnyWalletView: View {
    @EnvironmentObject var inSigSession: InSigSession
    @Environment(\.managedObjectContext) private var viewContext
    @State private var viewData = TnyWalletViewData()

    var body: some View {
        NavigationStack {
            VStack {
                self.overviewChart()

                List {
                    ForEach(self.viewData.transactionRecords, id: \.self) { transaction in
                        self.TransactionRowView(transaction)
                    }.onDelete(perform: self.viewData.onDeleteTransaction)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task {
                            let _ = await self.inSigSession.syncEngine.quickSync(.moneyTransactions)
                            Task { @MainActor in
                                self.viewData.refresh()
                            }
                        }
                    } label: {
                        Label("Sync", systemImage: "arrow.2.circlepath")
                    }
                }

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
    private func overviewChart() -> some View {
        Chart {
            ForEach(self.viewData.trendData, id: \.date) { data in
                LineMark(x: .value("Date", data.date), y: .value("Money", data.amountChange))
                    .interpolationMethod(.cardinal(tension: 0.6))
                    .symbol(.circle)
            }
        }
        .padding()
        // Add chart modifiers to customize the axis, legends and grids
//        .chartXScale(domain: 25 ... 225)
//        .chartLegend(.hidden)
//        .chartXAxis(.hidden)
//        .chartYAxis {
//            AxisMarks { _ in
//                AxisValueLabel()
//            }
//        }
    }

    @ViewBuilder
    private func TransactionRowView(_ transaction: MoneyTransactionRecord) -> some View {
        // Creates a new recipe
        NavigationLink {
            // I need to wrap this in a lazy view, otherwise the init() function will run every time the link is created
            NavigationLazyView(TransactionEditorView(viewContext: self.viewContext, transaction: transaction))
        } label: {
            HStack(alignment: .label) {
                if let title = transaction.title, !title.isEmpty {
                    Text(title)
                } else if let sellerName = transaction.seller?.name, !sellerName.isEmpty {
                    Text(sellerName)
                } else if let categoryName = transaction.category?.name, !categoryName.isEmpty {
                    Text(categoryName)
                } else {
                    Text("-")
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
