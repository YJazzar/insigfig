//
//  SpinningView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//
import Combine
import SwiftUI

enum SyncStatusIconConstants {
    public static let syncedIconName = "checkmark"
    public static let unsyncedIconName = "arrow.2.circlepath"
    public static let unknownSyncStatusIconName = "x.circle"

    public static func getIconName(for status: SyncStatus) -> String {
        switch status {
        case .isSyncing,
             .hasChanges:
            return SyncStatusIconConstants.unsyncedIconName
        case .synced:
            return SyncStatusIconConstants.syncedIconName
        case .unknown:
            return SyncStatusIconConstants.unknownSyncStatusIconName
        }
    }

    public static func getSyncColor(syncToken: SyncToken?) -> Color {
        guard let syncToken else { return .orange }

        if syncToken.isSoftDeleted {
            return .red
        }

        if syncToken.isTokenOutOfDate() {
            return .orange
        }

        return .green
    }
}

struct SyncTokenStatusIcon: View {
    @ObservedObject var syncToken: SyncToken

    var body: some View {
        Group {
            if self.syncToken.isTokenOutOfDate() {
                SpinningSyncIcon(isRotating: self.syncToken.syncStatus == .isSyncing)
            } else {
                Image(systemName: SyncStatusIconConstants.syncedIconName)
            }
        }.foregroundColor(SyncStatusIconConstants.getSyncColor(syncToken: self.syncToken))
    }
}

struct SpinningSyncIcon: View {
    public var isRotating: Bool
    @State private var rotationDegrees = 0.0

    var body: some View {
        Image(systemName: SyncStatusIconConstants.unsyncedIconName)
            .rotationEffect(.degrees(rotationDegrees))
            .onChange(of: isRotating) { _, _ in
                self.updateAnimation()
            }
    }

    private func updateAnimation() {
        withAnimation(.linear(duration: 1)
            .speed(1).repeatForever(autoreverses: false))
        {
            self.rotationDegrees = self.isRotating ? 360.0 : 0
        }
    }
}

// class Wrapper: UIViewController {
//
//    private weak imageView: UIImageView?
//
//    override func loadView() {
//        super.loadView()
//
//    }
// }
//

class UIKitSyncTokenStatusIcon: UIView {
    class PaddedImageView: UIImageView {
        public var sidePadding: Int = 0

        override var alignmentRectInsets: UIEdgeInsets {
            let negPadding = Double(-1 * self.sidePadding) // negative because "anti-insets"
            return UIEdgeInsets(top: negPadding, left: negPadding, bottom: negPadding, right: negPadding)
        }
    }

    private weak var imageView: PaddedImageView?

    override init(frame: CGRect) {
        // imageView will contain the actual symbol
        let imageView = PaddedImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.sidePadding = 5

        // The background color
        let iconBackground = UIView(frame: frame)
        iconBackground.translatesAutoresizingMaskIntoConstraints = false
        iconBackground.backgroundColor = .black
        iconBackground.layer.opacity = 0.7
        iconBackground.layer.cornerRadius = 5

        super.init(frame: frame)
        iconBackground.addSubview(imageView)
        self.addSubview(iconBackground)

        NSLayoutConstraint.activate([
            // Center the icon
            imageView.topAnchor.constraint(equalTo: self.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: self.trailingAnchor),

            // Center the background color
            iconBackground.topAnchor.constraint(equalTo: self.topAnchor),
            iconBackground.bottomAnchor.constraint(equalTo: self.bottomAnchor),
            iconBackground.leadingAnchor.constraint(equalTo: self.leadingAnchor),
            iconBackground.trailingAnchor.constraint(equalTo: self.trailingAnchor)
        ])

        self.imageView = imageView
    }

    required init?(coder: NSCoder) {
//        fatalError("init(coder:) has not been implemented")
        super.init(coder: coder)
    }

    public func setSyncStatus(using token: SyncToken?) {
        self.imageView?.tintColor = UIColor(SyncStatusIconConstants.getSyncColor(syncToken: token))
        let iconName = SyncStatusIconConstants.getIconName(for: token?.syncStatus ?? .unknown)
        self.imageView?.image = UIImage(systemName: iconName)
    }
}

// class UIKitSyncTokenStatusIcon: UIImageView {
//    public func setSyncStatus(using token: SyncToken?) {
//        let iconName = SyncStatusIconConstants.getIconName(for: token?.syncStatus ?? .unknown)
//        let iconImage = UIImage(systemName: iconName)?
////            .withBackground(color: UIColor(white: 1, alpha: 0.7), opaque: false, alpha: 0.7)
//            .withTintColor(UIColor(SyncStatusIconConstants.getSyncColor(syncToken: token)), renderingMode: .alwaysOriginal)
//
////        let cfg = UIImage.SymbolConfiguration(scale: .medium)
////        let iconImage = UIImage(systemName: "arrow.down", withConfiguration: cfg)
//        let iv = UIImageView(image: iconImage)
//        iv.tintColor = .white
//        let icon = UIView(frame: CGRect(x: 0, y: 0, width: 30, height: 30))
//        icon.backgroundColor = .systemPink
//        icon.layer.cornerRadius = 5
//        icon.addSubview(iv)
//
//
//        addSubview(icon)
//        iv.translatesAutoresizingMaskIntoConstraints = false
//        icon.translatesAutoresizingMaskIntoConstraints = false
//        NSLayoutConstraint.activate([
//            iv.centerXAnchor.constraint(equalTo: icon.centerXAnchor),
//            iv.centerYAnchor.constraint(equalTo: icon.centerYAnchor),
//            icon.widthAnchor.constraint(equalToConstant: 30),
//            icon.heightAnchor.constraint(equalToConstant: 30),
//            // Add constraints to position icon as needed
//        ])
//
////        self.image = iconImage?.withBackground(color: UIColor(white: 0, alpha: 0.7), opaque: false, alpha: 0.7)
////        self.image = iconImage?.withTransluscent(color: .black, alpha: 0.7) //        SyncTokenStatusIcon(syncToken: token)
//        ////                            .contrast(5)
//        ////                            .font(.callout)
//        ////                            .bold()
//        ////                            .padding(5)
//        ////                            .background {
//        ////                                Rectangle()
//        ////                                    .fill(.black)
//        ////                                    .opacity(0.7)
//        ////                                    .cornerRadius(5, corners: .allCorners)
//    }
//
//    override var alignmentRectInsets: UIEdgeInsets {
//        return UIEdgeInsets(top: -10, left: -10, bottom: -10, right: -10)
//    }
// }

struct SpinningSyncIcon_Previews: PreviewProvider {
    static var previews: some View {
        SpinningSyncIcon(isRotating: false)
    }
}
