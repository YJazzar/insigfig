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
    // Creates the view controller with any parameters needed
    // Called a single time by SwiftUI when the view is being created
    func makeUIViewController(context: Context) -> GalleryViewController {
        let galleryViewController = GalleryViewController()
        return galleryViewController
    }

    // Not sure what this is used for lol (TODO: figure out if anything needs to be put here)
    func updateUIViewController(_ galleryViewController: GalleryViewController, context: Context) {}
}

/** We'll be using this class as the _actual_ UI component that hosts the UICollectionView */
class GalleryViewController: UIViewController {
    // Holds a reference to the UI component
    weak var collectionView: UICollectionView!

    // Date used by the UICollectionViewDataSource extension
    private var photoFetchResults: PHFetchResult<PHAsset>!
    private var imgTargetSize: CGSize!
    private var imgLoadOptions: PHImageRequestOptions!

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

        // Store the reference for later use, init the data source
        self.collectionView = collectionView
        self.initDataSource()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.collectionView.backgroundColor = .white
        self.collectionView.dataSource = self
        self.collectionView.delegate = self

        self.collectionView.register(GalleryCell.self, forCellWithReuseIdentifier: GalleryCell.ReuseIdentifier)
    }
}

/** This will house all the data related functions, including most importantly:
    - Figuring out how many elements our UICollectionView will display
    - Any loading code for each "cell" that our list will use to render
 */
extension GalleryViewController: UICollectionViewDataSource {
    func initDataSource() {
        // Get a list of all images
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        self.photoFetchResults = PHAsset.fetchAssets(with: .image, options: fetchOptions)

        // Figure out the size of all images:
//        let screenWidth = UIScreen.main.bounds.size.width
//        let screenHeight = UIScreen.main.bounds.size.height
//        self.imgTargetSize = CGSize(width: screenWidth/5 + 3, height: screenWidth/5 + 3)
        let side = min(UIScreen.main.bounds.size.width / 3, UIScreen.main.bounds.size.height / 5)
        self.imgTargetSize = CGSize(width: side + 3, height: side + 5)
        self.imgLoadOptions = self.getImageDataRequestOptions(.highQualityFormat)
    }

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

        // Load the actual image:
        PHImageManager
            .default()
            .requestImage(for: self.photoFetchResults.object(at: index), targetSize: self.imgTargetSize, contentMode: .aspectFill, options: self.imgLoadOptions) { img, _ in
                guard let img = img else { return }

                cell.textLabel.text = "index: \(index)"
                cell.setImageData(index, img)
            }

        return cell
    }

    private func getImageDataRequestOptions(_ quality: PHImageRequestOptionsDeliveryMode) -> PHImageRequestOptions {
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = true
        requestOptions.deliveryMode = .highQualityFormat
        return requestOptions
    }
}

extension GalleryViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        print(indexPath.row + 1)
    }
}

extension GalleryViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize
    {
        return self.imgTargetSize
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        minimumLineSpacingForSectionAt section: Int) -> CGFloat
    {
        return 8
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        minimumInteritemSpacingForSectionAt section: Int) -> CGFloat
    {
        return 0
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout collectionViewLayout: UICollectionViewLayout,
                        insetForSectionAt section: Int) -> UIEdgeInsets
    {
        return UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
    }
}

struct GalleryViewController_Previews: PreviewProvider {
    static var previews: some View {
        GalleryView()
    }
}
