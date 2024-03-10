//
//  SpinningView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/2/23.
//
import Combine
import SwiftUI

struct SpinningSyncIcon: View {
    public var isRotating: Bool
    @State private var rotationDegrees = 0.0

    var body: some View {
        Image(systemName: "arrow.2.circlepath")
            .rotationEffect(.degrees(rotationDegrees))
            .onChange(of: isRotating) { prev, new in
                print("Received new state IN SPUNNGER THING \(prev) -> \(new)")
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

struct SpinningSyncIcon_Previews: PreviewProvider {
    static var previews: some View {
        SpinningSyncIcon(isRotating: false)
    }
}
