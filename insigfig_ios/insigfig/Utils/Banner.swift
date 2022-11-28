//
//  Banner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/27/22.
//

import Foundation
import SwiftUI

struct BannerData {
    let title: String
    var actionTitle: String? = nil
    // Level to drive tint colors and importance of the banner.
    var level: Level = .info

    enum Level {
        case info
        case warning
        case success

        var tintColor: Color {
            switch self {
            case .warning: return .yellow
            case .success: return .green
            case .info: return .blue
            }
        }
    }
}

struct BannerView: View {
    let data: BannerData
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(data.title)
            Spacer()
            Button(action: {
                action?()
            }
            ) {
                Text(data.actionTitle ?? "Action")
                    .foregroundColor(.white)
                    .padding(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .background(Rectangle().foregroundColor(Color.black.opacity(0.3)))
            }
        }
        .padding(EdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8))
        .background(data.level.tintColor)
    }
}

struct BannerViewModifier: ViewModifier {
    @Binding var isPresented: Bool
    let data: BannerData
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if isPresented {
                BannerView(data: self.data, action: self.action)
                    .animation(.easeInOut(duration: 1), value: 1)
                    .transition(AnyTransition.move(edge: .top).combined(with: .opacity))
                    .onTapGesture {
                        self.isPresented = false
                    }
            }
        }
    }
}

extension View {
    func banner(isPresented: Binding<Bool>, data: BannerData, action: (() -> Void)? = nil) -> some View {
        self.modifier(BannerViewModifier(isPresented: isPresented, data: data, action: action))
    }
}
