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

    func body(content: Content) -> some View {
        var isAlertPresented: Binding<Bool> {
            return Binding<Bool>(
                get: { self.alerts.activeAlertView != nil },
                set: { newValue in
                    if newValue == false {
                        withAnimation {
                            self.alerts.activeAlertView = nil
                        }
                    }
                }
            )
        }

        var isPopupPresented: Binding<Bool> {
            return Binding<Bool>(
                get: { self.alerts.activeToastType != nil },
                set: { newValue in
                    if newValue == false {
                        withAnimation {
                            self.alerts.activeToastType = nil
                        }
                    }
                }
            )
        }

        ZStack {
            content
                .alert(self.alerts.activeAlertView?.title ?? "No title found",
                       isPresented: isAlertPresented,
                       presenting: self.alerts.activeAlertView,
                       actions: { alertDefinition in
                           AnyView(alertDefinition.actions)
                       }, message: { alertDefinition in
                           AnyView(alertDefinition.message)
                       })
        }
        .popup(isPresented: isPopupPresented) {
            if let toastView = self.alerts.activeToastType?.buildToast() {
                AnyView(toastView)
            } else {
                EmptyView()
            }
        } customize: {
            $0.type(.floater(verticalPadding: 70))
                .position(.bottom)
                .autohideIn(2)
        }
        .viewLoadingShield(isLoading: self.$alerts.isLoadingShieldActive)
    }
}

extension View {
    func addInSigAlertsView() -> some View {
        modifier(InSigOverlaysView())
    }
}
