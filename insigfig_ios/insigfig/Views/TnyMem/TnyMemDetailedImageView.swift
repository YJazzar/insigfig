//
//  TnyMemDetailedImageView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import AVKit
import SwiftUI

struct TnyMemDetailedImageView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject private var inSigSession: InSigSession

    public var viewData: TnyMemViewData
    public var imageIndex: Int

    @State public var assetRecord: AssetRecord? = nil
    @State var imageData: UIImage? = nil
    @State var videoPlayer: AVPlayer? = nil
    @State var didErrorWhileLoading: Bool = false
    @State var isCodableInfoShowing: Bool = false

    var body: some View {
        VStack {
            if let videoPlayer = self.videoPlayer {
                ZoomableScrollView {
                    VideoPlayer(player: videoPlayer)
                }
            }
            else if let highResImage = self.imageData {
                ZoomableScrollView {
                    Image(uiImage: highResImage)
                        .resizable()
                        .scaledToFit()
                }
            }
            else if self.didErrorWhileLoading {
                Text("Error")
            }
            else {
                ProgressView()
            }
        }
        .sheet(isPresented: self.$isCodableInfoShowing) {
            CodedAssetInfoSheet()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Info") {
                    self.isCodableInfoShowing = true
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Resend") {
                    self.assetRecord?.caption = "\(Int.random(in: 0 ... 12))"
                    CoreDataUtils.safeSaveChanges(self.viewContext)
                    Task {
                        debugPrint(await self.inSigSession.syncEngine.quickSync(.photos))
                    }
                }
            }
        }
        .onAppear {
            self.setPlaybackMode()
        }
        .task {
            // First get the Asset record that we need to load
            self.assetRecord = self.viewData.getAsset(at: self.imageIndex)
            guard let assetRecord = self.assetRecord else {
                self.didErrorWhileLoading = true
                return
            }

            // Next, if it's an image, simply load the full resolution image and display it
            if assetRecord.assetType == .image {
                self.imageData = await self.viewData.loadHighestResImageData(at: self.imageIndex)
                self.didErrorWhileLoading = self.imageData == nil
            }

            // If it's a video, get the URL and create the player for it
            else {
                guard let videoUrl = await self.viewData.getVideoUrl(for: assetRecord)
                else {
                    self.didErrorWhileLoading = true
                    return
                }

                self.videoPlayer = AVPlayer(url: videoUrl)
                self.videoPlayer?.play()
            }
        }
    }

    @MainActor public func CodedAssetInfoSheet() -> some View {
        let assetRecord = self.viewData.getAsset(at: self.imageIndex)
        let codedRecord = CR_AssetRecord.toCodable(fromRecord: assetRecord)
        let jsonString = codedRecord?.getPrettyJson() ?? "Could not convert the record into a Codable Record"
        let clientPropsJsonString = codedRecord?.clientProps?.getPrettyJson() ?? "No client props found"

        return ScrollView {
            ScrollView(.horizontal) {
                LazyVStack(alignment: .leading) {
                    GroupBox {
                        Text("AssetRecord = \(jsonString)")
                            .fixedSize()
                            .monospaced()
                            .font(.caption)
                    }

                    GroupBox {
                        Text("AssetRecordClientProps = \(clientPropsJsonString)")
                            .fixedSize()
                            .monospaced()
                            .font(.caption)
                    }
                }
            }
        }
    }

    private func setPlaybackMode() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        }
        catch {
            print("Setting category to AVAudioSessionCategoryPlayback failed in TnyMemDetailedImageView.setPlaybackMode()")
        }
    }
}
