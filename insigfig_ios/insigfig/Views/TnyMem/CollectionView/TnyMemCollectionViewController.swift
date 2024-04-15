//
//  TnyMemCollectionViewController.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/13/24.
//

import PhotosUI
import SwiftUI

/** A UIKit representable object to interface with SwiftUI part of the application */
struct TnyMemCollectionViewControllerRepresentable: UIViewControllerRepresentable {
    let viewData: TnyMemViewData

    // Creates the view controller with any parameters needed
    // Called a single time by SwiftUI when the view is being created
    func makeUIViewController(context: Context) -> TnyMemCollectionViewController {
        let collectionViewController = TnyMemCollectionViewController()
        collectionViewController.viewData = self.viewData
        return collectionViewController
    }

    // Not sure what this is used for lol (TODO: figure out if anything needs to be put here)
    func updateUIViewController(_ collectionViewController: TnyMemCollectionViewController, context: Context) {}
}

class MyOwnFlowLayout: UICollectionViewFlowLayout {
//    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
//        return truex
//    }
}

/** We'll be using this class as the _actual_ UI component that hosts the UICollectionView */
class TnyMemCollectionViewController: UIViewController {
    typealias CellView = TnyMemCollectionCellView

    // Holds a reference to the UI component
    weak var collectionView: UICollectionView!

    var viewData: TnyMemViewData!

    override func loadView() {
        super.loadView()

        let flowLayout = MyOwnFlowLayout()
        flowLayout.estimatedItemSize = .zero

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: flowLayout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(collectionView)

        // Make it full screen
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: self.view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor)
        ])

        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.backgroundColor = .clear
        self.view.backgroundColor = .clear

        // Store the reference for later use, init the data source
        self.collectionView = collectionView
        self.viewData.setCollectionView(reference: collectionView)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.collectionView.backgroundColor = .clear
        self.collectionView.dataSource = self
        self.collectionView.delegate = self
        self.collectionView.register(CellView.self, forCellWithReuseIdentifier: CellView.ReuseIdentifier)
    }
}

/** This will house all the data related functions, including most importantly:
    - Figuring out how many elements our UICollectionView will display
    - Any loading code for each "cell" that our list will use to render
 */
extension TnyMemCollectionViewController: UICollectionViewDataSource {
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 1
    }

    /** Used by the controller to figure out how many elements are in the list in a given list */
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return self.viewData.assets.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CellView.ReuseIdentifier, for: indexPath) as! CellView
        let index = indexPath.row

        // Load the actual image:
        self.viewData.fastLoadImageCellData(for: cell, at: index)

        return cell
    }
}

extension TnyMemCollectionViewController: UICollectionViewDelegate {
    /** When an image/cell is clicked, this method is executed */
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CellView.ReuseIdentifier, for: indexPath) as! CellView

//        self.viewData.selectNewImage(withAsset: self.photoFetchResults.object(at: indexPath.row))
        print("PHAsset data: ")
        print(self.viewData.assets[indexPath.row])
        print("--------\n\n\n")
    }
}

extension TnyMemCollectionViewController: UICollectionViewDelegateFlowLayout {
    // MARK: UICollectionViewDelegateFlowLayout
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return self.viewData.imgCellSize
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return 0
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 0
    }

//    override func shouldInvalidateLayoutForBoundsChange() -> Bool {
//        return true
//    }

//    // no idea
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        sizeForItemAt indexPath: IndexPath) -> CGSize
//    {
//        return self.viewData.imgCellSize
//    }
//
//    // Not sure lol
//    func collectionView(_ collectionView: UICollectionView, shouldSpringLoadItemAt indexPath: IndexPath, with context: UISpringLoadedInteractionContext) -> Bool {
//        return true
//    }
//
//    // Set the size for each cell (i think lol)
//    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForFooterInSection section: Int) -> CGSize {
//        return self.viewData.imgCellSize
//    }
//
//    // Maybe also the size for each cell... or maybe the section header?
//    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, referenceSizeForHeaderInSection section: Int) -> CGSize {
//        return self.viewData.imgCellSize // CGSize(width: self.viewData.imgCellSize.width, height: self.viewData.imgCellSize.height / 2)
//    }
//
//    // MARK: Spacing and padding callbacks
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        minimumLineSpacingForSectionAt section: Int) -> CGFloat
//    {
//        return 1
//    }
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        minimumInteritemSpacingForSectionAt section: Int) -> CGFloat
//    {
//        return 1
//    }
//
//    func collectionView(_ collectionView: UICollectionView,
//                        layout collectionViewLayout: UICollectionViewLayout,
//                        insetForSectionAt section: Int) -> UIEdgeInsets
//    {
//        return UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
//    }
}
