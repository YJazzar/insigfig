//
//  InSigAlerts.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Foundation

//
//  InSigSession.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 7/22/23.
//

import Foundation
import PopupView
import SwiftUI

class InSigAlerts: ObservableObject {
    @Published public var signInStatusToast: AlertState = .hidden
    @Published public var failedToSwitchServerShowing: AlertState = .hidden

    init() {}
}

enum AlertState {
    case hidden
    case visible
}

// Converts the AlertState binding type to a simple boolean for any view that requires a Binding<Bool>
extension Binding where Value == AlertState {
    var isVisible: Binding<Bool> {
        return Binding<Bool>(
            get: { self.wrappedValue == .visible },
            set: {
                if $0 == false {
                    self.wrappedValue = .hidden
                } else {
                    self.wrappedValue = .visible
                }
            }
        )
    }
}
