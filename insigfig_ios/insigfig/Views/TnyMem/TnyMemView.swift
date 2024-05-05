//
//  TnyMemView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import SwiftUI

struct TnyMemView: View {
    @EnvironmentObject var inSigSession: InSigSession
    @StateObject private var viewData = TnyMemViewData()

    var body: some View {
        NavigationStack {
            VStack {
                if self.viewData.photoAuthorizationStatus == .notDetermined {
                    ProgressView()
                }

                else if self.viewData.photoAuthorizationStatus != .authorized {
                    Text("Check your settings and make sure the app has access to all your photos")
                        .padding(10)
                } else if self.viewData.isAuthorizedToReadPhotos == true {
                    TnyMemCollectionViewControllerRepresentable(viewData: self.viewData)
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        StartOrCancelPhotosBatcherTaskButton(photosBatcher: self.inSigSession.photosBatcher)
                    } label: {
                        Label("", systemImage: "ellipsis.circle.fill")
                            .foregroundStyle(.tint)
                            .symbolRenderingMode(.hierarchical)
                    }
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task {
                            await self.inSigSession.syncEngine.quickSync(.photos)
                        }
                    } label: {
                        Label("Sync", systemImage: "arrow.2.circlepath")
                    }
                }
            }

            .environment(self.viewData)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}

struct StartOrCancelPhotosBatcherTaskButton: View {
    @ObservedObject public var photosBatcher: PhotosBatcher

    var body: some View {
        if self.photosBatcher.isTaskActive {
            Button("Cancel sync") {
                Task {
                    await self.photosBatcher.cancelTask()
                }
            }
        } else {
            Button("Start sync") {
                Task {
                    await self.photosBatcher.startBatching()
                }
            }
        }
    }
}

struct SingleAssetThumbnail: View {
    public var assetRecord: CR_AssetRecord
    @State private var imageData: Data? = nil

    var body: some View {
        GroupBox {
            Text(self.assetRecord.fileName)
            if let data = self.imageData,
               let image = UIImage(data: data)
            {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }.task {
            self.imageData = await PhotoUtils.loadImageData(codedAsset: self.assetRecord)
        }
    }
}

#Preview {
    TnyMemView()
}
