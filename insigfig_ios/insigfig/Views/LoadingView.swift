//
//  LoadingView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 6/18/23.
//

import SwiftUI

struct LoadingView: ViewModifier {
    @Binding var isLoading: Bool

    func body(content: Content) -> some View {
        GeometryReader { geometry in
            ZStack {
                content
                    .disabled(self.isLoading)
                    .blur(radius: self.isLoading ? 4 : 0)

                if self.isLoading {
                    HStack {
                        ProgressView()
                    }
                    .frame(width: geometry.size.width / 2,
                           height: geometry.size.height / 10)
                    .background(Color.secondary.colorInvert())
                    .foregroundColor(Color.primary)
                    .cornerRadius(20)
                    .opacity(self.isLoading ? 1 : 0)
                }
            }
        }
    }
}

extension View {
    func viewLoadingShield(isLoading: Binding<Bool>) -> some View {
        modifier(LoadingView(isLoading: isLoading))
    }
}

struct LoadingView_Previews: PreviewProvider {
    struct WrappedLoadingViewPreview: View {
        @State private var isLoading = true

        var body: some View {
            VStack {
                Spacer()
                HStack {
                    Spacer()
                }
                Text("some content")
                Spacer()
            }.viewLoadingShield(isLoading: self.$isLoading)
                .task {
                    Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                        withAnimation {
                            self.isLoading.toggle()
                        }
                    }
                }
        }
    }

    static var previews: some View {
        WrappedLoadingViewPreview()
    }
}
