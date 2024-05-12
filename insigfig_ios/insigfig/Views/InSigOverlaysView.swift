//
//  InSigAlertsView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Foundation
import SwiftUI

struct CustomPillView<Content: View>: View {
    private var content: Content

    @EnvironmentObject var alerts: InSigOverlays
    @State private var isPopupPresenting: Bool = false
    @State var activeToastType: (any InSigToastProtocol)?

    private let autoHideIn = 2.0
    private let insertionAnimationDuration = 0.1
    private let removalAnimationDuration = 0.2

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        self.content
            .overlay(alignment: .bottom, content: {
                if let toast = self.alerts.activeToastType {
                    self.renderedToastView(toast.toastView)
                }
            })
            .onReceive(self.alerts.$activeToastType) { active in
                guard active != nil else { return }
                assert(self.isPopupPresenting == false)

                // Delay to make sure the existing toast has time to close
                TaskHelper.background(delay: self.removalAnimationDuration, completion: {
                    withAnimation(.snappy(duration: self.insertionAnimationDuration)) {
                        self.isPopupPresenting = true
                    }
                })

                // Delay to make sure the existing toast has time to close
                TaskHelper.background(delay: self.autoHideIn, completion: {
                    withAnimation(.snappy(duration: self.removalAnimationDuration)) {
                        self.isPopupPresenting = false
                        self.alerts.activeToastType = nil
                    }
                })
            }
    }

    @ViewBuilder
    private func renderedToastView(_ toastView: any View) -> some View {
        if self.isPopupPresenting {
            AnyView(toastView)
                .padding([.bottom], 70)
                .transition(.asymmetric(
                    insertion: .push(from: .bottom),
                    removal: .opacity)
                )
        }
    }
}

struct InSigOverlaysView: ViewModifier {
    @EnvironmentObject var userState: UserInfo
    @EnvironmentObject var alerts: InSigOverlays

    @State var test: Bool = false
    @State var isAlertPresented: Bool = false
    @State var isPopupPresented: Bool = false

    func body(content: Content) -> some View {
        CustomPillView {
            content
                .alert(self.alerts.activeAlertView?.title ?? "No title found",
                       isPresented: self.$isAlertPresented,
                       presenting: self.alerts.activeAlertView,
                       actions: { alertDefinition in
                           AnyView(alertDefinition.actions)
                       }, message: { alertDefinition in
                           AnyView(alertDefinition.message)
                       })
        }
        .viewLoadingShield(isLoading: self.$alerts.isLoadingShieldActive)
        .onReceive(self.alerts.$activeAlertView) { active in
            guard active != nil else { return }
            // Detect when the next alert needs to be shown
            withAnimation {
                self.isAlertPresented = true
            }
        }
        .onChange(of: self.isAlertPresented) { old, new in
            // Detect when the alert finishes running
            if old == true, new == false {
                withAnimation {
                    self.alerts.activeAlertView = nil
                }
            }
        }
    }
}

extension View {}

extension View {
    func addInSigAlertsView() -> some View {
        modifier(InSigOverlaysView())
    }
}
