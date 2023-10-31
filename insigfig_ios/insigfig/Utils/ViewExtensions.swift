//
//  ViewExtensions.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/9/22.
//

import Foundation
import SwiftUI

public enum SwipeType: String {
    case leftSwipe
    case rightSwipe
    case downSwipe
    case upSwipe
}

public extension View {
    func onSwipeGesture(handler callback: @escaping (_ type: SwipeType) -> Void) -> some View {
        return self.gesture(DragGesture(minimumDistance: 10, coordinateSpace: .local)
            .onEnded { value in
                print("\(value.translation.width) x \(value.translation.height)")

                let horizontalAmount = value.translation.width
                let verticalAmount = value.translation.height

                let swipeType: SwipeType
                if abs(horizontalAmount) > abs(verticalAmount) {
                    swipeType = horizontalAmount < 0 ? .leftSwipe : .rightSwipe
                } else {
                    swipeType = verticalAmount < 0 ? .upSwipe : .downSwipe
                }

                callback(swipeType)
            })
    }
}

extension UIImage {
    public enum ScaleMode {
        case aspectFill
        case aspectFit
    }

    func scale(_ size: CGSize, _ mode: ScaleMode) -> UIImage? {
        var scaledImageRect = CGRect.zero

        let aspectWidth: CGFloat = size.width / self.size.width
        let aspectHeight: CGFloat = size.height / self.size.height

        let aspectRatio: CGFloat = mode == .aspectFill ? max(aspectWidth, aspectHeight) : min(aspectWidth, aspectHeight)

        scaledImageRect.size.width = self.size.width * aspectRatio
        scaledImageRect.size.height = self.size.height * aspectRatio
        scaledImageRect.origin.x = (size.width - scaledImageRect.size.width) / 2.0
        scaledImageRect.origin.y = (size.height - scaledImageRect.size.height) / 2.0

        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        self.draw(in: scaledImageRect)
        let scaledImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return scaledImage
    }
}

// extension Binding {
//     func toUnwrapped<T>(defaultValue: T) -> Binding<T> where Value == Optional<T>  {
//        Binding<T>(get: { self.wrappedValue ?? defaultValue }, set: { self.wrappedValue = $0 })
//    }
// }

extension Binding {
    init(_ source: Binding<Value?>, _ defaultValue: Value) {
        // Ensure a non-nil value in `source`.
        if source.wrappedValue == nil {
            source.wrappedValue = defaultValue
        }
        // Unsafe unwrap because *we* know it's non-nil now.
        self.init(source)!
    }
}

extension String {
    static func isNullOrEmpty(_ string: String?) -> Bool {
        guard let string else { return true }
        return string.count <= 0
    }
}

public extension View {
    @ViewBuilder func hidden(_ shouldHide: Bool) -> some View {
        switch shouldHide {
        case true: self.hidden()
        case false: self
        }
    }
}

extension View {
    func addMockEnvObjects(skipMockingData: Bool = false) -> some View {
        if !skipMockingData {
            PersistenceController.mockPreviewData()
        } else {
            PersistenceController.usePreviewViewContext = true
        }
        let context = PersistenceController.getViewContext()

        let session = InSigSession()

        return self
            .addInSigAlertsView()
            .addSessionEnvObjects(using: session)
            .environment(\.managedObjectContext, context)
    }

    func addSessionEnvObjects(using session: InSigSession) -> some View {
        return self.environmentObject(session)
            .environmentObject(session.userState)
            .environmentObject(session.userSettings)
            .environmentObject(session.syncContext)
            .environmentObject(session.kratosClient)
            .environmentObject(session.serverConnection)
            .environmentObject(session.envManager)
            .environmentObject(session.inSigOverlays)
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

//
// extension Data {
//    var prettyPrintedJSONString: String? { /// NSString gives us a nice sanitized debugDescription
//        guard let object = try? JSONSerialization.jsonObject(with: self, options: []),
//              let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]),
//              let prettyPrintedString = String(data: data, encoding: .utf8) else { return nil }
//
//        return prettyPrintedString
//    }
//
//    var prettyString: NSString? {
////        JSONSerializa
//        return NSString(data: self, encoding: String.Encoding.utf8.rawValue) ?? nil
//    }
// }
