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

/** We'll be using this class as the _actual_ UI component that hosts the UICollectionView */
class TnyMemCollectionViewController: UIViewController {
    typealias CellView = TnyMemCollectionCellView

    // Holds a reference to the UI component
    weak var collectionView: UICollectionView!

    var viewData: TnyMemViewData!

    override func loadView() {
        super.loadView()

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: self.createBasicListLayout())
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
//        collectionView.backgroundColor = .clear
//        self.view.backgroundColor = .clear

        // Store the reference for later use, init the data source
        self.collectionView = collectionView
        self.viewData.setCollectionView(reference: collectionView)
    }

    func createBasicListLayout() -> UICollectionViewLayout {
//        let imageWidth: NSCollectionLayoutDimension = .absolute(self.viewData.imgCellSize.width)
//        let imageHeight: NSCollectionLayoutDimension = .absolute(self.viewData.imgCellSize.height)
//        let inset: CGFloat = 1.5
//
//        // Item
//        let itemSize = NSCollectionLayoutSize(widthDimension: imageWidth, heightDimension: .fractionalHeight(1))
//        let item = NSCollectionLayoutItem(layoutSize: itemSize)
//        item.contentInsets = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)
//
//        // Group
//        let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: imageHeight)
//        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
//
//        // Section
//        let section = NSCollectionLayoutSection(group: group)
//        section.contentInsets = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)
//
//        let headerItemSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(5))
//        let headerItem = NSCollectionLayoutBoundarySupplementaryItem(layoutSize: headerItemSize, elementKind: UICollectionView.elementKindSectionHeader, alignment: .top)
//        section.boundarySupplementaryItems = [headerItem]
//
//        return UICollectionViewCompositionalLayout(section: section)
        let fraction: CGFloat = 1 / 3
        let inset: CGFloat = 2.5

        // Item
        let itemSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(fraction), heightDimension: .fractionalHeight(1))
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        item.contentInsets = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)

        // Group
        let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .fractionalWidth(fraction))
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])

        // Section
        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)

        // Supplementary Item
        let headerItemSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(100))
        let headerItem = NSCollectionLayoutBoundarySupplementaryItem(layoutSize: headerItemSize, elementKind: UICollectionView.elementKindSectionHeader, alignment: .top)
        section.boundarySupplementaryItems = [headerItem]

        return UICollectionViewCompositionalLayout(section: section)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.collectionView.backgroundColor = .clear
        self.collectionView.dataSource = self
        self.collectionView.delegate = self
        self.collectionView.register(CellView.self, forCellWithReuseIdentifier: CellView.ReuseIdentifier)
        self.collectionView.register(TnyMemHeader.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: TnyMemHeader.ReuseIdentifier)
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

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        guard kind == UICollectionView.elementKindSectionHeader else { fatalError("Are we now including a footer? ") }
        let sectionHeader = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: TnyMemHeader.ReuseIdentifier,
            for: indexPath
        ) as! TnyMemHeader

        return sectionHeader
    }
}

extension TnyMemCollectionViewController: UICollectionViewDelegate {
    /** When an image/cell is clicked, this method is executed */
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
//        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CellView.ReuseIdentifier, for: indexPath) as! CellView
//        print("PHAsset data: ")
//        print(self.viewData.assets[indexPath.row])

        let vc = UIHostingController(rootView: TnyMemDetailedImageView(viewData: self.viewData, imageIndex: indexPath.row))
        self.navigationController?.pushViewController(vc, animated: true)
    }
}

extension TnyMemCollectionViewController: UICollectionViewDelegateFlowLayout {
    // MARK: UICollectionViewDelegateFlowLayout
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        return self.viewData.imgCellSize
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return 3
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 0
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        referenceSizeForHeaderInSection section: Int
    ) -> CGSize {
//        guard self.viewData.assets.count > 0 else {
//                return .zero
//        return .init(
//            width: collectionView.bounds.size.width,
//            height: 70
//        )
//        }

        // Get the view for the first header
        let indexPath = IndexPath(row: 0, section: section)
        let headerView = self.collectionView(collectionView, viewForSupplementaryElementOfKind: UICollectionView.elementKindSectionHeader, at: indexPath)

        // Use this view to calculate the optimal size based on the collection view's width
        return headerView.systemLayoutSizeFitting(CGSize(width: collectionView.frame.width, height: UIView.layoutFittingExpandedSize.height),
                                                  withHorizontalFittingPriority: .required, // Width is fixed
                                                  verticalFittingPriority: .fittingSizeLevel) // Height can be as large as needed
//        return .init(
//            width: collectionView.bounds.size.width,
//            height: 70
//        )
    }
}
