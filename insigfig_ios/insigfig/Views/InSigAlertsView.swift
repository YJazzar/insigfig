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
    func addInSigAlertsView(inSigAlerts: Binding<InSigAlerts>) -> some View {
        modifier(InSigAlertsView(alerts: inSigAlerts))
    }
}
