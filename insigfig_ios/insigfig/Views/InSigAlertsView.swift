//
//  InSigAlertsView.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Foundation
import SwiftUI

struct InSigAlertsView: ViewModifier {
    @EnvironmentObject var userState: UserInfo
    @Binding var alerts: InSigAlerts

    func body(content: Content) -> some View {
        content
//            .viewLoadingShield(isLoading: self.$alerts.isSwitchingEnvironmentInProgress.isVisible)

            // Pill view showing when a user's status changes
            .popup(isPresented: self.$alerts.signInStatusToast.isVisible) {
                Text(self.userState.status.getText())
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(self.userState.status.getColor())
                    .cornerRadius(20.0)
            } customize: {
                $0.type(.floater(verticalPadding: 70))
                    .position(.bottom)
                    .autohideIn(2)
            }

            // Failed to switch server toast message
            .popup(isPresented: self.$alerts.failedToSwitchServerShowing.isVisible) {
                Text("Failed to switch environments")
                    .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                    .background(.red)
                    .cornerRadius(20.0)
            } customize: {
                $0.type(.floater(verticalPadding: 70))
                    .position(.bottom)
                    .autohideIn(4)
            }

            .alertPatched(isPresented: self.$alerts.forceSwitchEnvironment.isVisible) {
                Alert(
                    title: Text("Continue switch?"),
                    message: Text("You are currently offline. Attempting to switch to a different environment without connecting to the current one will permanently delete any un-synced changes"),
                    primaryButton: .default(Text("Don't switch")) {
                        self.alerts.forceSwitchEnvironment.returnValue = .stopAction
                    },
                    secondaryButton: .destructive(Text("Switch anyways")) {
                        self.alerts.forceSwitchEnvironment.returnValue = .continueAction
                    }
                )
            }.onReceive(self.alerts.forceSwitchEnvironment.$isVisible) {
                print("visibility changed: \($0)")
            }
//            .alert("Continue switch?", isPresented: self.$alerts.forceSwitchEnvironment.isVisible) {
//                Button("Don't switch", role: .cancel) {
//                    self.alerts.forceSwitchEnvironment.returnValue = .stopAction
//                }
//
//                Button("Switch anyways", role: .destructive) {
//                    self.alerts.forceSwitchEnvironment.returnValue = .continueAction
//                }
//
//            } message: {
//                Text("You are currently offline. Attempting to switch to a different environment without connecting to the current one will permanently delete any un-synced changes")
//            }.onReceive(self.alerts.forceSwitchEnvironment.$isVisible) {
//                print("visibility changed: \($0)")
//            }
    }
}

extension View {
    func addInSigAlertsView(inSigAlerts: Binding<InSigAlerts>) -> some View {
        modifier(InSigAlertsView(alerts: inSigAlerts))
    }
}

public extension View {
    // TODO: figure out if these popups still need this hack (or if this hack is even working in the first place)
    func alertPatched(isPresented: Binding<Bool>, content: () -> Alert) -> some View {
        self.overlay(
            EmptyView().alert(isPresented: isPresented, content: content),
            alignment: .bottomTrailing
        )
    }
}
