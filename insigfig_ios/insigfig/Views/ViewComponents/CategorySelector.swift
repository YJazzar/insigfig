//
//  CategorySelector.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/5/23.
//

import SwiftUI

struct CategorySelector: View {
    @Environment(\.managedObjectContext) private var viewContext
    
    /// The value entered by the user
    @Binding public var categoryOutput: CategoryRecord?
    
    /// This returns the values that are being predicted based on the predictable values
    @State private var predictedCategories: [CategoryRecord]
    
    /// All possible predictable values from the table of category definitions
    @FetchRequest private var categoryList: FetchedResults<CategoryRecord>
    
    /// Current input of the user in the TextField.
    @State private var textFieldInput: String
    @State private var searchFieldInput: String
    @State private var showingAllOptionsInSheet: Bool = false
    @State private var animatedIsFocused: Bool = false // an animated version of isFocused
    @FocusState private var isFocused: Bool
    
    @State private var categoryDesc: CategoryDescriptors
    
    /// Placeholder in empty TextField
    var ghostText: String
    /// Title for the sheet launched when searching a large list of categories
    var searchSheetTitle: String
    
    private let logger = LoggerFactory("CategorySelector")
    
    init(categoryDesc: CategoryDescriptors,
         categoryInput: Binding<CategoryRecord?>,
         ghostText: String,
         searchSheetTitle: String)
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
        self._searchFieldInput = .init(initialValue: "")
        self.ghostText = ghostText
        self.searchSheetTitle = searchSheetTitle
    }
    
    var body: some View {
        VStack {
            // The actual input field
            HStack {
                TextField(self.ghostText, text: self.$textFieldInput)
                    .focused(self.$isFocused)
                    .autocorrectionDisabled()
                    .foregroundColor(self.categoryOutput == nil ? .red : .primary)
    
                Spacer()
                
                self.showAllOptionsButton()
            }
            
            Section {
                if !self.showingAllOptionsInSheet, self.categoryOutput == nil, let firstPredictedValue = self.predictedCategories.first {
                    self.categoryRowButton(category: firstPredictedValue)
                }
            }.padding(.leading, 5)
        }
        .onChange(of: self.textFieldInput, perform: { _ in
            withAnimation {
                self.categoryOutput = nil
                self.makePrediction(self.textFieldInput)
            }
        })
        // Animates whenever the "show all" button is displayed or not based on focus
        .onChange(of: self.isFocused) { newValue in
            withAnimation {
                self.animatedIsFocused = newValue
                if !newValue {
                    self.predictedCategories = []
                }
            }
        }
        .sheet(isPresented: self.$showingAllOptionsInSheet, content: self.allOptionsSheet)
    }
    
    // MARK: Helper ViewBuilders
    
    @ViewBuilder
    func allOptionsSheet() -> some View {
        NavigationView {
            List {
                // If there is nothing predicted and user has something written, then maybe they're trying to create a new category
                if !self.searchFieldInput.isEmpty, self.categoryOutput == nil {
                    Button("Create \"\(self.searchFieldInput)\"...") {
                        withAnimation {
                            self.createCategory(usingName: self.searchFieldInput)
                        }
                    }.buttonStyle(BorderlessButtonStyle())
                }
                
                // Show all categories if there is nothing predicted yet
                if self.predictedCategories.isEmpty, self.searchFieldInput.isEmpty {
                    ForEach(self.categoryList, id: \.self) { predictedCategory in
                        self.categoryRowButton(category: predictedCategory)
                    }
                    .onDelete(perform: self.deleteRows)
                    .id(self.categoryList.count)
                } else {
                    // For each of the categories that might match, create a button for it
                    ForEach(self.predictedCategories, id: \.self) { predictedCategory in
                        self.categoryRowButton(category: predictedCategory)
                    }
                    .onDelete(perform: self.deleteRows)
                    .id(self.predictedCategories.count)
                }
            }
            .listStyle(.plain)
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle(self.searchSheetTitle)
            .searchable(text: self.$searchFieldInput, placement: .navigationBarDrawer(displayMode: .always))
            .onChange(of: self.searchFieldInput, perform: { _ in
                withAnimation {
                    self.categoryOutput = nil
                    self.makePrediction(self.searchFieldInput)
                }
            })
        }
        .onAppear(perform: { self.makePrediction(self.searchFieldInput) })
        .onDisappear(perform: {
            self.predictedCategories = []
        })
    }
    
    @ViewBuilder
    func categoryRowButton(category: CategoryRecord) -> some View {
        if !category.isSoftDeleted() {
            HStack {
                Button("\(category.name ?? "")") {
                    withAnimation {
                        self.showingAllOptionsInSheet = false
                        self.categoryOutput = category
                        self.textFieldInput = category.name ?? self.textFieldInput
                        self.predictedCategories = []
                    }
                }
                Spacer()
            }
        }
    }
    
    @ViewBuilder
    func showAllOptionsButton() -> some View {
        // The "new" button in the textfield (but animate to hide whenever we're not focused)
        if self.animatedIsFocused {
            Button(action: {
                self.searchFieldInput = self.textFieldInput
                self.showingAllOptionsInSheet = true
            }, label: {
                Image(systemName: "magnifyingglass")
                    .font(Font.system(size: 20, weight: .regular))
            }).buttonStyle(BorderlessButtonStyle())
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
            
            // Assumes we can only delete rows in the "showAllOptions" sheet
            self.makePrediction(self.searchFieldInput)
        }
    }
    
    private func createCategory(usingName name: String) {
        let newCategory = CategoryRecord(context: self.viewContext)
        newCategory.name = name
        newCategory.descriptor = self.categoryDesc.rawValue
        
        do {
            try self.viewContext.save()
            self.logger.debug("New Category data saved: \(newCategory)")
            self.categoryOutput = newCategory
            self.textFieldInput = newCategory.name ?? ""
            self.showingAllOptionsInSheet = false
        } catch {
            self.logger.error("Could not save the category being edited.")
            _ = InSigError(
                title: "Failed to save in CategoryRecord",
                msg: "A new category was being created, but the changes were not saved properly.",
                inner_err: String(describing: error)
            )
        }
    }
    
    /// Makes prediction based on current input
    private func makePrediction(_ searchTerm: String) {
        var newPredictedCategories: [CategoryRecord] = []
        let searchTerm = searchTerm.lowercased() // self.showingAllOptionsInSheet ? self.searchFieldInput.lowercased() : self.textFieldInput.lowercased()
        
        print("predicting with text: \(searchTerm)")
            
        // We should only predict if there is some input
        if searchTerm.isEmpty {
            self.predictedCategories = []
            return
        }
            
        // For each category in the database:
        for category in self.categoryList {
            guard let categoryName = category.name else {
                continue
            }
                
            // Detect if a valid category was chosen
            if categoryName.lowercased() == searchTerm {
                self.categoryOutput = category
                self.textFieldInput = category.name ?? self.textFieldInput
            }
                
            // If there is a possible match, add it to the predicted array
            if categoryName.lowercased().contains(searchTerm) {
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
    
    static var previews: some View {
        Form {
            List {
                Section {
                    CategorySelector(
                        categoryDesc: .TB_RecipeCategory,
                        categoryInput: Self.$testOutput,
                        ghostText: "Category",
                        searchSheetTitle: "Search for a category"
                    ).addMockEnvObjects()
                }
            }
        }
    }
}
