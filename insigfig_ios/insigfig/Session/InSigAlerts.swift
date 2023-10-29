//
//  InSigAlerts.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Combine
import Foundation
import PopupView
import SwiftUI

class InSigAlerts: ObservableObject {
    @Published public var signInStatusToast: AlertState = .init()

    // "State" variables related environment switching
    @Published public var failedToSwitchServerShowing: AlertState = .init()
    @Published public var isSwitchingEnvironmentInProgress: AlertState = .init()
    @Published public var forceSwitchEnvironment: AlertStateWithReturnValue<AlertReturnValues.ContinueOrNot> = .init()

    @Published public var testAlert: Bool = false

    init() {}
}

class AlertState: ObservableObject {
//    public enum Visibility {
//        case hidden
//        case visible
//    }

    @Published public var isVisible: Bool = false
}

//
//// Converts the AlertState binding type to a simple boolean for any view that requires a Binding<Bool>
// extension Binding where Value == AlertState.Visibility {
//    var isVisible: Binding<Bool> {
//        return Binding<Bool>(
//            get: { self.wrappedValue == .visible },
//            set: {
//                if $0 == false {
//                    self.wrappedValue = .hidden
//                } else {
//                    self.wrappedValue = .visible
//                }
//            }
//        )
//    }
// }

// A subclass of Alert State that extends it to be used with the "continue" alerts we might want to show
class AlertStateWithReturnValue<ReturnValues: RawRepresentable>: AlertState {
    @Published public var returnValue: ReturnValues?

    var subscription: AnyCancellable?
    public func resetAndSubscribe(completion: @escaping (ReturnValues) -> Void) {
        self.returnValue = nil
        self.subscription = self.$returnValue.sink { returnValueToPropagate in
            if let returnValueToPropagate {
                completion(returnValueToPropagate)
                self.subscription = nil
            }
        }
    }
}

enum AlertReturnValues {
    enum ContinueOrNot: Int {
        case continueAction
        case stopAction
    }
}
