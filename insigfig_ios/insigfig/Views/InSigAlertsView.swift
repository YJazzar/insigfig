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
    @EnvironmentObject var alerts: InSigAlerts

    @State var test: Bool = false

    func body(content: Content) -> some View {
        ZStack {
            content
                .onReceive(self.alerts.forceSwitchEnvironment.$isVisible) {
                    print("visibility changed: \($0)")
                }
                .onReceive(self.alerts.forceSwitchEnvironment.$isVisible) {
                    print("visibility changed: \($0)")
                }

                .alert(isPresented: self.$test) {
                    Alert(
                        title: Text("Test alert"),
                        message: Text("Does this work?"),
                        primaryButton: .default(Text("eh")) {
                            self.test = false
                        },
                        secondaryButton: .default(Text("eh")) {
                            self.test = false
                        }
                    )
                }
                .alert(isPresented: self.$alerts.testAlert) {
                    Alert(
                        title: Text("Test alert the first one"),
                        message: Text("Does this work?"),
                        primaryButton: .default(Text("eh")) {
                            self.alerts.forceSwitchEnvironment.returnValue = .stopAction
                        },
                        secondaryButton: .destructive(Text("eh 2.0")) {
                            self.alerts.forceSwitchEnvironment.returnValue = .continueAction
                        }
                    )
                }
            Button("Test alert local") {
                self.test = true
            }

//                .alert("Test Alert", isPresented: .constant(self.alerts.testAlert)) {
//                    Button("eh") {
//                        self.alerts.testAlert = false
//                    }
//                    Button("eh") {
//                        self.alerts.testAlert = false
//                    }
//                } message: {
//                    Text("Does this work?")
//                }
            ////
//            VStack {
//                Button("Test alert local") {
//                    self.test = true
//                }.alertPatched(isPresented: self.$test) {
//                    Alert(
//                        title: Text("Test alert"),
//                        message: Text("Does this work?"),
//                        primaryButton: .default(Text("eh")) {
//                            self.test = false
//                        },
//                        secondaryButton: .default(Text("eh")) {
//                            self.test = false
//                        }
//                    )
//                }
//
//                Text("self.alerts.testAlert = \(String(describing: self.test))")
//                Text("self.alerts.testAlert = \(String(describing: self.alerts.testAlert))")
//
//                Button("Test alert envy") {
//                    self.alerts.testAlert = true
//                }
//            }.buttonStyle(BorderedButtonStyle())

            EmptyView()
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
                }

            EmptyView()
                .alert("Continue switch?", isPresented: self.$alerts.forceSwitchEnvironment.isVisible) {
                    Button("Don't switch", role: .cancel) {
                        self.alerts.forceSwitchEnvironment.returnValue = .stopAction
                    }

                    Button("Switch anyways", role: .destructive) {
                        self.alerts.forceSwitchEnvironment.returnValue = .continueAction
                    }

                } message: {
                    Text("You are currently offline. Attempting to switch to a different environment without connecting to the current one will permanently delete any un-synced changes")
                }
        }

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
    }
}

extension View {
    func addInSigAlertsView() -> some View {
        modifier(InSigAlertsView())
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
