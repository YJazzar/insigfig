//
//  GalleryViewController.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/7/22.
//

import PhotosUI
import SwiftUI

/** A UIKit representable object to interface with SwiftUI part of the application */
struct GalleryViewControllerRepresentable: UIViewControllerRepresentable {
    let viewData: SelectedImageData
    let photoFetchResults: PHFetchResult<PHAsset>?

    // Creates the view controller with any parameters needed
    // Called a single time by SwiftUI when the view is being created
    func makeUIViewController(context: Context) -> GalleryViewController {
        let galleryViewController = GalleryViewController()
        galleryViewController.viewData = self.viewData
        galleryViewController.photoFetchResults = self.photoFetchResults
        return galleryViewController
    }

    // Not sure what this is used for lol (TODO: figure out if anything needs to be put here)
    func updateUIViewController(_ galleryViewController: GalleryViewController, context: Context) {}
}

/** We'll be using this class as the _actual_ UI component that hosts the UICollectionView */
class GalleryViewController: UIViewController {
    // Holds a reference to the UI component
    weak var collectionView: UICollectionView!
//    weak var navigation

    // Date used by the UICollectionViewDataSource extension
    var photoFetchResults: PHFetchResult<PHAsset>!
    private var imgCellSize: CGSize!
    private var imgResToLoad: CGSize!
    private var imgLoadOptions: PHImageRequestOptions!

    var viewData: SelectedImageData!

    override func loadView() {
        super.loadView()

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(collectionView)

        // Make it full screen
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: self.view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
        ])

        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.backgroundColor = .black
        self.view.backgroundColor = .black

        // Store the reference for later use, init the data source
        self.collectionView = collectionView

        // Figure out the size of all images:
        let side = (UIScreen.main.bounds.size.width / 3) - 1.75
        self.imgCellSize = CGSize(width: side, height: side)
        self.imgResToLoad = CGSize(width: side * 1.25, height: side * 1.25)
        self.imgLoadOptions = self.getImageDataRequestOptions(.highQualityFormat)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.collectionView.backgroundColor = .white
        self.collectionView.dataSource = self
        self.collectionView.delegate = self

        self.collectionView.register(GalleryCell.self, forCellWithReuseIdentifier: GalleryCell.ReuseIdentifier)
    }

    private func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.deliveryMode = .highQualityFormat
        return requestOptions
    }
}

/** This will house all the data related functions, including most importantly:
    - Figuring out how many elements our UICollectionView will display
    - Any loading code for each "cell" that our list will use to render
 */
extension GalleryViewController: UICollectionViewDataSource {
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 1
    }

    /** Used by the controller to figure out how many elements are in the list in a given list */
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return self.photoFetchResults?.count ?? 0
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: GalleryCell.ReuseIdentifier, for: indexPath) as! GalleryCell
        let index = indexPath.row
        let asset: PHAsset = self.photoFetchResults.object(at: index)

        // Load the actual image:
        PHImageManager
            .default()
            .requestImage(
                for: asset,
                targetSize: self.imgResToLoad,
                contentMode: .aspectFill,
                options: self.imgLoadOptions
            ) { img, _ in
                guard let img = img else { return }
                cell.setImageData(index, img, self.imgCellSize)
            }

        return cell
    }
}

extension GalleryViewController: UICollectionViewDelegate {
    /** When an image/cell is clicked, this method is executed */
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
//        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: GalleryCell.ReuseIdentifier, for: indexPath) as! GalleryCell
//
//        // Temporary. create a UIScrollView here
//        let scrollView = UIScrollView()
        ////        scrollView.delegate = context.coordinator // for viewForZooming(in:)
//        scrollView.maximumZoomScale = 20
//        scrollView.minimumZoomScale = 1
//        scrollView.bouncesZoom = true
//
//        // create a UIHostingController to hold our SwiftUI content
//        let hostedView = cell.imageView!
//        hostedView.translatesAutoresizingMaskIntoConstraints = true
//        hostedView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
//        hostedView.frame = scrollView.bounds
//        scrollView.addSubview(hostedView)
//
//        // Testing a navigation controller from here:
//        let transition = CATransition()
//        transition.duration = 0.5
//        transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
//        transition.type = CATransitionType.fade
//        self.navigationController?.view.layer.add(transition, forKey: nil)
//        _ = self.navigationController?.pushViewController(scrollView.inst, animated: false)

        self.viewData.selectNewImage(withAsset: self.photoFetchResults.object(at: indexPath.row))
        print("PHAsset data: ")
        print(self.photoFetchResults.object(at: indexPath.row))
        print("--------\n\n\n")
//        let cell = collectionView.cellForItem(at: indexPath) as! GalleryCell
//        cell.animate()
//        self.viewData.imageFrame = cell.frame
//        print("\(cell.frame.)")
    }
}

extension GalleryViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        collectionView.backgroundColor = .clear
        return self.imgCellSize
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        minimumLineSpacingForSectionAt section: Int) -> CGFloat
    {
        return 3
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        minimumInteritemSpacingForSectionAt section: Int) -> CGFloat
    {
        return 1
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        insetForSectionAt section: Int) -> UIEdgeInsets
    {
        return UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
    }
}

struct GalleryViewController_Previews: PreviewProvider {
    static var previews: some View {
        GalleryView()
    }
}
