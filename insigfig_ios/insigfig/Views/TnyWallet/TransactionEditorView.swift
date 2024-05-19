//
//  TransactionEditorView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 5/12/24.
//

import CoreData
import SwiftUI

struct TransactionEditorView: View {
    @EnvironmentObject var inSigOverlays: InSigOverlays
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.presentationMode) var presentation
    private let logger = LoggerFactory("TransactionEditorView")

    @State private var transactionReflection: MoneyTransactionReflection
    @State private var originalTransaction: MoneyTransactionRecord?
    private var isCreatingNew: Bool {
        return self.originalTransaction == nil
    }

    init(viewContext: NSManagedObjectContext, transaction: MoneyTransactionRecord?) {
        self.originalTransaction = transaction
        self.transactionReflection = .createReflection(srcRecord: transaction)
    }

    var body: some View {
        Form {
            Section("Info") {
                self.titleField()
                self.storeInputField()
                self.categoryInputField()
                self.amountInputField()
                self.dateInputField()
            }

            Section("Notes") {
                self.notesEditor()
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationTitle(self.isCreatingNew ? "Log new transaction" : "Edit transaction")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: self.onDismissBackButtonClick) {
                    HStack {
                        Image(systemName: "chevron.backward")
                        Text("Back")
                    }
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") {
                    self.saveTransaction()
                }
            }
        }
    }

    @ViewBuilder
    private func titleField() -> some View {
        VStack(alignment: .leading) {
            StyledLabeledContent("Title:") {
                TextField("Enter title", text: self.$transactionReflection.title)
            }

            if let titleErrors: String = self.transactionReflection.errors?.titleErrors {
                Text(titleErrors).foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private func notesEditor() -> some View {
        ExpandableTextEditor(content: self.$transactionReflection.notes, placeholder: "Enter notes")
    }

    @ViewBuilder
    private func amountInputField() -> some View {
        VStack(alignment: .leading) {
            StyledLabeledContent("Amount:") {
                HStack {
                    TextField("Enter amount", value: self.$transactionReflection.amountChange, format: .currency(code: "USD"))
                        .keyboardType(.decimalPad)

                    Spacer()
                    Button("+/-") {
                        self.transactionReflection.amountChange *= -1
                    }
                }
            }

            if let amountErrors: String = self.transactionReflection.errors?.amountChangeErrors {
                Text(amountErrors).foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private func categoryInputField() -> some View {
        VStack(alignment: .leading) {
            StyledLabeledContent("Category:") {
                CategorySelector(
                    categoryDesc: .TW_MoneyTransaction,
                    categoryInput: self.$transactionReflection.category,
                    ghostText: "Category",
                    searchSheetTitle: "Transaction Category"
                )
            }
            if let categoryErrors: String = self.transactionReflection.errors?.categoryErrors {
                Text(categoryErrors).foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private func storeInputField() -> some View {
        VStack(alignment: .leading) {
            StyledLabeledContent("Store:") {
                CategorySelector(
                    categoryDesc: .TW_StoreList,
                    categoryInput: self.$transactionReflection.seller,
                    ghostText: "Store",
                    searchSheetTitle: "Store Category"
                )
            }
            if let categoryErrors: String = self.transactionReflection.errors?.categoryErrors {
                Text(categoryErrors).foregroundColor(.red)
            }
        }
    }

    @ViewBuilder
    private func dateInputField() -> some View {
        StyledLabeledContent("Date:") {
            DatePicker("", selection: self.$transactionReflection.date)
        }
    }
}

// MARK: User action related logic
extension TransactionEditorView {
    func onDismissBackButtonClick() {
        self.logger.debug("Click: Back button clicked in transaction editor")
        Task {
            let result = await self.inSigOverlays.showAlert(using: InSigAlerts.ExitWithoutSaving())
            switch result {
            case .cancel:
                logger.debug("Click: Cancel was clicked. User is back in the editor")

            case .dontSave:
                logger.debug("Click: Transaction editor was closed without saving.")
                self.undoTransactionEdits()

            case .save:
                self.saveTransaction()
            }
        }
    }

    private func undoTransactionEdits() {
        self.presentation.wrappedValue.dismiss()
    }

    private func saveTransaction() {
        self.transactionReflection.revalidate()
        guard self.transactionReflection.errors?.hasErrors == false else { return }

        // Actually save the new data and dismiss the view
        let targetTransaction = self.originalTransaction ?? MoneyTransactionRecord(context: self.viewContext)
        self.transactionReflection.insertReflectionInto(object: targetTransaction)
        CoreDataUtils.safeSaveChanges(self.viewContext)
        self.presentation.wrappedValue.dismiss()
    }
}

// #Preview {
//    TransactionEditorView()
// }
