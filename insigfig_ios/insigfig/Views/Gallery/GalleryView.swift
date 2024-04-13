////
////  GalleryView.swift
////  insigfig
////
////  Created by Yousuf Jazzar on 12/7/22.
////
//
//import PhotosUI
//import SwiftUI
//
//struct GalleryView: View {
//
//    @StateObject var viewData: SelectedImageData = .init()
//    @State var photoFetchResults: PHFetchResult<PHAsset>?
//
//    var body: some View {
//        NavigationView {
//            VStack {
//                if self.photoFetchResults == nil {
//                    ProgressView()
//                }
//
//                if self.photoFetchResults != nil {
//                    GalleryViewControllerRepresentable(
//                        viewData: self.viewData,
//                        photoFetchResults: self.photoFetchResults
//                    )
//                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
//                    .edgesIgnoringSafeArea([.horizontal, .bottom])
//                }
//
//                // Show the selected image if it exists
//                NavigationLink(
//                    destination: DetailedImageView(viewData: self.viewData),
//                    isActive: self.$viewData.showExpandedImage
//                ) {
//                    EmptyView()
//                }
//            }
//            // .task {
//            //     await self.inSigSession.photosBatcher.startBatching()
//            // }
//            
//        }
//    }
//
//    
//}
//
//struct GalleryView_Previews: PreviewProvider {
//    static var previews: some View {
//        GalleryView()
//    }
//}
