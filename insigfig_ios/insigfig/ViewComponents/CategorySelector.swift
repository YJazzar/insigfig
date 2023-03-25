//
//  CategorySelector.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/5/23.
//

import SwiftUI

struct CategorySelector: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    /// All possible predictable values from the table of category definitions
    @FetchRequest var categoryList: FetchedResults<CategoryDef>
    
    @Binding var categoryOutput: CategoryDef?
    
    /// This returns the values that are being predicted based on the predictable values
    @State var predictedCategories: [CategoryDef]
    
    /// Current input of the user in the TextField.
    @State var textFieldInput: String
    @State private var isBeingEdited: Bool = false
    @FocusState private var isFocused: Bool
    @State private var isShowAllButtonVisible: Bool = false
    
    /// Things related to the new category creation form
    @State private var newCategoryAlertShowing: Bool = false
    @State private var newCategoryName: String = ""
    
    @State private var categoryDesc: CategoryDescriptors
    
    /// Placeholder in empty TextField
    var ghostText: String?
    
    private let logger = LoggerFactory("CategorySelector")
    
    init(categoryDesc: CategoryDescriptors,
         categoryInput: Binding<CategoryDef?>,
         ghostText: String? = "")
    {
        // Get the list of valid categories
        self._categoryList = FetchRequest(
            sortDescriptors: [NSSortDescriptor(keyPath: \CategoryDef.name, ascending: true)],
            predicate: NSPredicate(format: "descriptor == %@", categoryDesc.rawValue)
        )
        
        self._categoryOutput = categoryInput
        self._textFieldInput = .init(initialValue: categoryInput.wrappedValue?.name ?? "")
        self._predictedCategories = .init(initialValue: [])
        self._categoryDesc = .init(initialValue: categoryDesc)
        self.ghostText = ghostText
    }
    
    var body: some View {
        // The actual input field
        HStack {
            TextField(self.ghostText ?? "", text: self.$textFieldInput)
//                .border(.blue)
                .focused(self.$isFocused)
            if self.categoryOutput == nil {
                Image(systemName: "x.circle")
                    .foregroundColor(.red)
                    .font(Font.system(size: 20, weight: .bold))
            }
            Spacer()
            
            // The "new" button in the textfield
            Button {
                self.newCategoryAlertShowing = true
            } label: { Image(systemName: "plus.circle")
                .font(Font.system(size: 20, weight: .bold))
            }
        }
        // The dialog presented to the user when they try to create a new category
        .alert("New category", isPresented: self.$newCategoryAlertShowing, actions: {
            TextField(self.ghostText ?? "", text: self.$newCategoryName)
            Button("Create") {
                logger.info("Click: User created new category with the name \"\(self.newCategoryName)\"")
                withAnimation {
                    self.createCategory()
                }
            }.keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel, action: {
                logger.info("Click: Cancel was clicked in the category creation alert. User is back in the editor")
            })
        })
        .onChange(of: self.textFieldInput, perform: { _ in
            withAnimation {
                self.categoryOutput = nil
                self.makePrediction()
            }
        })
        
        // For each of the categories that might match, create a button for it
        ForEach(self.predictedCategories, id: \.self) { predictedCategory in
            if !predictedCategory.isDeleted {
                Button("\(predictedCategory.name ?? "")") {
                    withAnimation {
                        self.categoryOutput = predictedCategory
                        self.textFieldInput = predictedCategory.name ?? self.textFieldInput
                        self.predictedCategories = []
                    }
                }
            }
        }
        .onDelete(perform: self.deleteRows)
        .id(self.categoryList.count)
        
        if self.isShowAllButtonVisible {
            Button("Show all") {
                var allCategories: [CategoryDef] = []
                for category in self.categoryList {
                    allCategories.append(category)
                }
                withAnimation {
                    self.isShowAllButtonVisible = false
                    self.predictedCategories = allCategories
                }
            }
        }
        
        // Animates whenever the "show all" button is displayed or not based on focus
        EmptyView()
            .onChange(of: self.isFocused) { newValue in
                withAnimation {
                    self.isShowAllButtonVisible = newValue
                    if !newValue {
                        self.predictedCategories = []
                    }
                }
            }
    }
    
    func deleteRows(_ indexSet: IndexSet) {
        withAnimation {
            indexSet.forEach { index in
            
                do {
                    if self.categoryList.count > index {
                        let cat = self.categoryList[index]
                        guard cat != self.categoryOutput else { return }
                        
                        try cat.validateForDelete()
                        viewContext.delete(cat)
                    }
                } catch {
                    self.logger.error("Could not delete the category \(String(describing: self.categoryList[index].name)).")
                    _ = InSigError(
                        title: "Failed to delete in CategoryDef",
                        msg: "A category was being deleted, but core data said we can't yet. \(String(describing: self.categoryList[index]))",
                        inner_err: String(describing: error)
                    )
                }
            }
            self.makePrediction()
        }
    }
    
    private func createCategory() {
        let newCategory = CategoryDef(context: self.viewContext)
        newCategory.name = self.newCategoryName
        newCategory.descriptor = self.categoryDesc.rawValue
        
        do {
            if self.viewContext.hasChanges {
                try self.viewContext.save()
                self.logger.debug("New Category data saved: \(newCategory)")
                self.newCategoryAlertShowing = false
                self.categoryOutput = newCategory
                self.textFieldInput = newCategory.name ?? ""
            } else {
                // This line will probably be impossible to hit
                self.logger.debug("New Category data didn't change, nothing to be saved.")
            }
        } catch {
            self.logger.error("Could not save the category being edited.")
            _ = InSigError(
                title: "Failed to save in CategoryDef",
                msg: "A new category was being created, but the changes were not saved properly.",
                inner_err: String(describing: error)
            )
        }
    }
    
    /// Makes prediciton based on current input
    private func makePrediction() {
        self.predictedCategories = []
        self.isShowAllButtonVisible = true
            
        // We should only predict if there is some input
        if self.textFieldInput.isEmpty {
            return
        }
            
        // For each category in the database:
        for category in self.categoryList {
            guard let categoryName = category.name else {
                continue
            }
                
            // Short circuit if the user already typed in a valid category
            if categoryName.lowercased() == self.textFieldInput.lowercased() {
                self.categoryOutput = category
                self.textFieldInput = category.name ?? self.textFieldInput
                self.predictedCategories = []
                    
                return
            }
                
            // If there is a possible match, add it to the predicted array
            if categoryName.lowercased().contains(self.textFieldInput.lowercased()) {
                if !self.predictedCategories.contains(category) {
                    self.predictedCategories.append(category)
                }
            }
        }
        
        if self.predictedCategories.isEmpty {}
    }
}

struct CategorySelector_Previews: PreviewProvider {
    static var previews: some View {
//        let selectValues =
//            let currentText =
        Form {
//            CategorySelector(
//                predictableValues: .constant(["one", "two", "three"]),
//                textFieldInput: .constant("on")
//            )
        }
    }
}
