////
////  GalleryViewController.swift
////  insigfig
////
////  Created by Yousuf Jazzar on 12/7/22.
////
//
//import PhotosUI
//import SwiftUI
//
///** A UIKit representable object to interface with SwiftUI part of the application */
//struct GalleryViewControllerRepresentable: UIViewControllerRepresentable {
//    let viewData: SelectedImageData
//    let photoFetchResults: PHFetchResult<PHAsset>?
//
//    // Creates the view controller with any parameters needed
//    // Called a single time by SwiftUI when the view is being created
//    func makeUIViewController(context: Context) -> GalleryViewController {
//        let galleryViewController = GalleryViewController()
//        galleryViewController.viewData = self.viewData
//        galleryViewController.photoFetchResults = self.photoFetchResults
//        return galleryViewController
//    }
//
//    // Not sure what this is used for lol (TODO: figure out if anything needs to be put here)
//    func updateUIViewController(_ galleryViewController: GalleryViewController, context: Context) {}
//}
//
///** We'll be using this class as the _actual_ UI component that hosts the UICollectionView */
//class GalleryViewController: UIViewController {
//    // Holds a reference to the UI component
//    weak var collectionView: UICollectionView!
//
//    // Date used by the UICollectionViewDataSource extension
//    var photoFetchResults: PHFetchResult<PHAsset>!
//    private var imgCellSize: CGSize!
//    private var imgResToLoad: CGSize!
//    private var imgLoadOptions: PHImageRequestOptions!
//
//    var viewData: SelectedImageData!
//
//    override func loadView() {
//        super.loadView()
//
//        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())
//        collectionView.translatesAutoresizingMaskIntoConstraints = false
//        self.view.addSubview(collectionView)
//
//        // Make it full screen
//        NSLayoutConstraint.activate([
//            collectionView.topAnchor.constraint(equalTo: self.view.topAnchor),
//            collectionView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
//            collectionView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
//            collectionView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor)
//        ])
//
//        collectionView.contentInsetAdjustmentBehavior = .never
//        collectionView.backgroundColor = .clear
//        self.view.backgroundColor = .clear
//
//        // Store the reference for later use, init the data source
//        self.collectionView = collectionView
//
//        // Figure out the size of all images:
//        let side = (UIScreen.main.bounds.size.width / 3) - 1.75
//        self.imgCellSize = CGSize(width: side, height: side)
////        self.imgResToLoad = CGSize(width: side * 2, height: side * 2)
//        self.imgResToLoad = CGSize(width: side * 1.25, height: side * 1.25)
//        self.imgLoadOptions = self.getImageDataRequestOptions(.opportunistic)
//    }
//
//    override func viewDidLoad() {
//        super.viewDidLoad()
//
//        self.collectionView.backgroundColor = .white
//        self.collectionView.dataSource = self
//        self.collectionView.delegate = self
//
//        self.collectionView.register(GalleryCell.self, forCellWithReuseIdentifier: GalleryCell.ReuseIdentifier)
//    }
//
//    private func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode) -> PHImageRequestOptions {
//        let requestOptions = PHImageRequestOptions()
//        requestOptions.isSynchronous = false
//        requestOptions.deliveryMode = .opportunistic
//        return requestOptions
//    }
//}
//
///** This will house all the data related functions, including most importantly:
//    - Figuring out how many elements our UICollectionView will display
//    - Any loading code for each "cell" that our list will use to render
// */
//extension GalleryViewController: UICollectionViewDataSource {
//    func numberOfSections(in collectionView: UICollectionView) -> Int {
//        return 1
//    }
//
//    /** Used by the controller to figure out how many elements are in the list in a given list */
//    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
//        return self.photoFetchResults?.count ?? 0
//    }
//
//    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
//        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: GalleryCell.ReuseIdentifier, for: indexPath) as! GalleryCell
//        let index = indexPath.row
//        let asset: PHAsset = self.photoFetchResults.object(at: index)
//
////        if asset.mediaType == .video {
////            let ro = PHVideoRequestOptions()
////            ro.isNetworkAccessAllowed = true
////            ro.deliveryMode = .mediumQualityFormat
////
////            // Load the actual image:
////            let reqId = PHImageManager
////                .default()
////                .requestPlayerItem(forVideo: asset, options: ro) { img, _ in
////                    guard let img = img else { return }
////                    cell.setImageData(index, img, self.imgCellSize)
////                }
////
////            cell.reqId = reqId
////        }
////        else {
//        // Load the actual image:
//        let reqId = PHImageManager
//            .default()
//            .requestImage(
//                for: asset,
//                targetSize: self.imgResToLoad,
//                contentMode: .aspectFill,
//                options: self.imgLoadOptions
//            ) { img, _ in
//                guard let img = img else { return }
//                cell.setImageData(index, img, self.imgCellSize)
//            }
//        cell.reqId = reqId
////        }
//
//        return cell
//    }
//}
//
//extension GalleryViewController: UICollectionViewDelegate {
//    /** When an image/cell is clicked, this method is executed */
//    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
////        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: GalleryCell.ReuseIdentifier, for: indexPath) as! GalleryCell
//
//        self.viewData.selectNewImage(withAsset: self.photoFetchResults.object(at: indexPath.row))
//        print("PHAsset data: ")
//        print(self.photoFetchResults.object(at: indexPath.row))
//        print("--------\n\n\n")
//    }
//}
//
//extension GalleryViewController: UICollectionViewDelegateFlowLayout {
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        sizeForItemAt indexPath: IndexPath) -> CGSize {
//        collectionView.backgroundColor = .clear
//        return self.imgCellSize
//    }
//
//    func collectionView(_ collectionView: UICollectionView, shouldSpringLoadItemAt indexPath: IndexPath, with context: UISpringLoadedInteractionContext) -> Bool {
//        return true
//    }
//
//    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForFooterInSection section: Int) -> CGSize {
//        return self.imgCellSize
//    }
//
//    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize {
//        return CGSize(width: self.imgCellSize.width, height: self.imgCellSize.height / 2)
//    }
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        minimumLineSpacingForSectionAt section: Int) -> CGFloat {
//        return 3
//    }
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
//        return 1
//    }
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        insetForSectionAt section: Int) -> UIEdgeInsets {
//        return UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
//    }
//}
//
//struct GalleryViewController_Previews: PreviewProvider {
//    static var previews: some View {
//        GalleryView()
//    }
//}
