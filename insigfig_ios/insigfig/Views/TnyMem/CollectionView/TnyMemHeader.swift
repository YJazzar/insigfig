//
//  TnyMemHeader.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 4/20/24.
//

import Foundation
import SwiftUI
import UIKit

public class TnyMemHeader: UICollectionReusableView {
    static let ReuseIdentifier: String = "TnyMemHeader"
    private var wrappedView: UIHostingController<TnyMemHeader_SwiftUI>

    override init(frame: CGRect) {
        self.wrappedView = UIHostingController(rootView: TnyMemHeader_SwiftUI())
        super.init(frame: frame)
        self.addSubview(self.wrappedView.view)

        self.wrappedView.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            self.wrappedView.view.topAnchor.constraint(equalTo: self.topAnchor),
            self.wrappedView.view.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            self.wrappedView.view.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            self.wrappedView.view.trailingAnchor.constraint(equalTo: self.trailingAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private struct TnyMemHeader_SwiftUI: View {
    @EnvironmentObject private var viewData: TnyMemViewData

    var body: some View {
        BorderedCard(fullWidth: true) {
            Text(self.viewData.debugDescription)
            Image(systemName: "externaldrive")
            Text("hi there")
            Text("hi there")
            Text("hi there")
            Text("hi there")
        }
    }
}
