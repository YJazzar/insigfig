//
//  InSigAlertsView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Foundation
import SwiftUI

struct InSigOverlaysView: ViewModifier {
    @EnvironmentObject var userState: UserInfo
    @EnvironmentObject var alerts: InSigOverlays

    @State var test: Bool = false
    @State var isAlertPresented: Bool = false
    @State var isPopupPresented: Bool = false

    func body(content: Content) -> some View {
        ZStack {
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
        .popup(isPresented: self.$isPopupPresented) {
            if let toast = self.alerts.activeToastType {
                AnyView(toast.toastView)
            } else {
                EmptyView()
            }
        } customize: {
            $0.type(.floater(verticalPadding: 70))
                .position(.bottom)
                .autohideIn(1.5)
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
        .onReceive(self.alerts.$activeToastType) { active in
            guard active != nil else { return }
            // Delay to make sure the existing toast has time to close
            TaskHelper.background(delay: 0.5, completion: {
                withAnimation {
                    self.isPopupPresented = true
                }
            })
        }
        .onChange(of: self.isPopupPresented) { old, new in
            // Detect when the toast notification auto hides
            if old == true, new == false {
                withAnimation {
                    self.alerts.activeToastType = nil
                }
            }
        }
    }
}

extension View {
    func addInSigAlertsView() -> some View {
        modifier(InSigOverlaysView())
    }
}
