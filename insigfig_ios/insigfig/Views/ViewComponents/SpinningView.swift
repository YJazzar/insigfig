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

class UIKitSyncTokenStatusIcon: UIView {
    class PaddedImageView: UIImageView {
        public var sidePadding: Int = 0

        override var alignmentRectInsets: UIEdgeInsets {
            let negPadding = Double(-1 * self.sidePadding) // negative because "anti-insets"
            return UIEdgeInsets(top: negPadding, left: negPadding, bottom: negPadding, right: negPadding)
        }
    }

    static var imageMap: [String: UIImage] = [:]

    private weak var imageView: PaddedImageView?
    private var currentColor: Color?
    private var currentSyncStatus: SyncStatus?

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
        super.init(coder: coder)
    }

    public func setSyncStatus(using token: SyncToken?) {
        let newColor = SyncStatusIconConstants.getSyncColor(syncToken: token)
        guard self.currentColor != newColor || self.currentSyncStatus != token?.syncStatus
        else {
            return
        }

        self.imageView?.tintColor = UIColor(newColor)
        self.imageView?.image = Self.getImage(for: token?.syncStatus ?? .unknown)
        self.currentColor = newColor
        self.currentSyncStatus = token?.syncStatus
    }

    public static func getImage(for status: SyncStatus) -> UIImage? {
        let iconName = SyncStatusIconConstants.getIconName(for: status)
        if let image = UIKitSyncTokenStatusIcon.imageMap[iconName] {
            return image
        }

        let image = UIImage(systemName: iconName)
        UIKitSyncTokenStatusIcon.imageMap[iconName] = image
        return image
    }
}

struct SpinningSyncIcon_Previews: PreviewProvider {
    static var previews: some View {
        SpinningSyncIcon(isRotating: false)
    }
}
