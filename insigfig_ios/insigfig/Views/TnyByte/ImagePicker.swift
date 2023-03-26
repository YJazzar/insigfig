//
//  ImagePicker.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 3/26/23.
//

import Foundation
import PhotosUI
import SwiftUI

struct PHPicker: UIViewControllerRepresentable {
    @Environment(\.presentationMode) var presentationMode
    @Binding var fileUrl: URL?
    
    class Coordinator: NSObject, UINavigationBarDelegate, PHPickerViewControllerDelegate {
        let parent: PHPicker
        var lastComponent = ""
        
        init(_ parent: PHPicker) {
            self.parent = parent
        }
        
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            if let resultsItem = results.first {
                let fileManagerDefault = FileManager.default
                let paths = fileManagerDefault.urls(for: .applicationDirectory, in: .userDomainMask)
                let appPath = paths[0]
                
                let itemProvider = resultsItem.itemProvider
                if itemProvider.hasItemConformingToTypeIdentifier(UTType.item.identifier) {
                    itemProvider.loadFileRepresentation(forTypeIdentifier: UTType.item.identifier) { fileUrl, error in
                        if let url = fileUrl {
                            do {
                                guard url.startAccessingSecurityScopedResource() else { return }
                                let tempUrl = appPath.appending(path: url.lastPathComponent)
                                
                                try fileManagerDefault.replaceItem(at: tempUrl, withItemAt: url, backupItemName: nil, resultingItemURL: nil)
                                self.parent.fileUrl = tempUrl
                            } catch {
                                print(error)
                            }
                        }
                    }
                }
            }
            
            self.parent.presentationMode.wrappedValue.dismiss()
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .any(of: [.images, .videos])
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}
}
