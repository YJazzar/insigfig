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
    @FetchRequest var categoryList: FetchedResults<CategoryRecord>
    
    @Binding var categoryOutput: CategoryRecord?
    
    /// This returns the values that are being predicted based on the predictable values
    @State var predictedCategories: [CategoryRecord]
    
    /// Current input of the user in the TextField.
    @State var textFieldInput: String
    @State private var isBeingEdited: Bool = false
    @FocusState private var isFocused: Bool
    @State private var animatedIsFocused: Bool = false // an animated version of isFocused
    @State private var isShowAllButtonVisible: Bool = false
    
    /// Things related to the new category creation form
    @State private var newCategoryAlertShowing: Bool = false
    @State private var newCategoryName: String = ""
    
    @State private var categoryDesc: CategoryDescriptors
    
    /// Placeholder in empty TextField
    var ghostText: String?
    
    private let logger = LoggerFactory("CategorySelector")
    
    init(categoryDesc: CategoryDescriptors,
         categoryInput: Binding<CategoryRecord?>,
         ghostText: String? = "")
    {
        // Get the list of valid categories
        self._categoryList = FetchRequest(
            sortDescriptors: [NSSortDescriptor(keyPath: \CategoryRecord.name, ascending: true)],
            predicate: NSPredicate(format: "descriptor == %@", categoryDesc.rawValue)
        )
        
        self._categoryOutput = categoryInput
        self._textFieldInput = .init(initialValue: categoryInput.wrappedValue?.name ?? "")
        self._predictedCategories = .init(initialValue: [])
        self._categoryDesc = .init(initialValue: categoryDesc)
        self.ghostText = ghostText
    }
    
    var body: some View {
        Group {
            // The actual input field
            HStack {
                TextField(self.ghostText ?? "", text: self.$textFieldInput)
                    .focused(self.$isFocused)
                    .autocorrectionDisabled()
                    .foregroundColor(self.categoryOutput == nil ? .red : .primary)
    
                Spacer()
                
                self.sideButtons()
            }
            
            Section {
                // For each of the categories that might match, create a button for it
                ForEach(self.predictedCategories, id: \.self) { predictedCategory in
                    if !predictedCategory.isSoftDeleted() {
                        HStack {
                            Button("\(predictedCategory.name ?? "")") {
                                withAnimation {
                                    self.categoryOutput = predictedCategory
                                    self.textFieldInput = predictedCategory.name ?? self.textFieldInput
                                    self.predictedCategories = []
                                }
                            }
                            Spacer()
                        }
                    }
                }
                .onDelete(perform: self.deleteRows)
                .id(self.categoryList.count)
            }.padding(.leading, 10)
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
        // Animates whenever the "show all" button is displayed or not based on focus
        .onChange(of: self.isFocused) { newValue in
            withAnimation {
                self.isShowAllButtonVisible = newValue
                self.animatedIsFocused = newValue
                if !newValue {
                    self.predictedCategories = []
                }
            }
        }
    }
    
    // MARK: Helper ViewBuilders
    
    @ViewBuilder
    func sideButtons() -> some View {
        // The "new" button in the textfield (but animate to hide whenever we're not focused)
        if self.animatedIsFocused {
            Button(action: self.showCreateCategory, label: {
                Image(systemName: "plus.circle")
                    .font(Font.system(size: 20, weight: .bold))
            }).buttonStyle(BorderlessButtonStyle())
        }
        
        // Show all button can sometimes be hidden (ex: if the user just clicked on it...)
        if self.isShowAllButtonVisible {
            Button("Show all") {
                var allCategories: [CategoryRecord] = []
                for category in self.categoryList {
                    allCategories.append(category)
                }
                withAnimation {
                    self.isShowAllButtonVisible = false
                    self.predictedCategories = allCategories
                }
            }.buttonStyle(BorderlessButtonStyle())
        }
    }
    
    // MARK: Helper functions
    
    func deleteRows(_ indexSet: IndexSet) {
        withAnimation {
            indexSet.forEach { index in
            
                if self.categoryList.count > index {
                    let cat = self.categoryList[index]
                    guard cat != self.categoryOutput else { return }
                        
                    if cat.canSoftDelete() {
                        cat.softDelete()
                        self.logger.info("Deleted category: \(String(describing: self.categoryList[index]))")
                    } else {
                        self.logger.error("Could not soft delete the category \(String(describing: self.categoryList[index].name)).")
                        _ = InSigError(
                            title: "Failed to delete in CategoryRecord",
                            msg: "A category was being deleted, but the syncable record was not safe to soft delete yet. \(String(describing: self.categoryList[index]))"
                        )
                    }
                }
            }
            self.makePrediction()
        }
    }
    
    /// Shows the popup to create a new category, sets the popup text field to whatever was previously typed in
    private func showCreateCategory() {
        if self.categoryOutput == nil {
            self.newCategoryAlertShowing = true
            self.newCategoryName = self.textFieldInput
        }
    }
    
    private func createCategory() {
        let newCategory = CategoryRecord(context: self.viewContext)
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
                title: "Failed to save in CategoryRecord",
                msg: "A new category was being created, but the changes were not saved properly.",
                inner_err: String(describing: error)
            )
        }
    }
    
    /// Makes prediciton based on current input
    private func makePrediction() {
        var newPredictedCategories: [CategoryRecord] = []
        self.isShowAllButtonVisible = true
        
        print("predicting")
            
        // We should only predict if there is some input
        if self.textFieldInput.isEmpty {
            self.predictedCategories = []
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
                
            // If there is a possible match, add it to the predicted array if the max isn't hit yet
            if categoryName.lowercased().contains(self.textFieldInput.lowercased()) {
                if !newPredictedCategories.contains(category) {
                    newPredictedCategories.append(category)
                }
            }
        }
        
        self.predictedCategories = newPredictedCategories
    }
}

struct CategorySelector_Previews: PreviewProvider {
    @State private static var testOutput: CategoryRecord? = nil
    
    static func setupCategories() -> [CategoryRecord] {
        let vc = PersistenceController.preview.container.viewContext
        let arr = ["one", "one two", "three", "okay", "one two", "three", "okay"]
        var arr2: [CategoryRecord] = []
        for test in arr {
            let t = CategoryRecord(context: vc)
            t.name = test
            t.descriptor = CategoryDescriptors.TB_RecipeIngredient.rawValue
            arr2.append(t)
        }
        return arr2
    }
    
    static var previews: some View {
//        let selectValues =
//            let currentText =
        
        Form {
            List {
                Section {
                    CategorySelector(
                        categoryDesc: .TB_RecipeCategory,
                        categoryInput: Self.$testOutput,
                        ghostText: "Category"
                    )
                }
            }
        } // .onAppear(perform: Self.setupCategories)
    }
}
