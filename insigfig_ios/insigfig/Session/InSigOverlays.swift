//
//  InSigOverlays.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 9/11/23.
//

import Combine
import Foundation
import PopupView
import SwiftUI

class InSigOverlays: ObservableObject {
    public var overlayQueue: [OverlayTypes] = []

    @Published public var isLoadingShieldActive: Bool = false
    @Published public var activeToastType: (any InSigToastProtocol)? {
        didSet {
            print(String(describing: self.overlayQueue))
            if self.activeToastType == nil {
                self.popNextFromQueue()
            }
        }
    }

    @Published public var activeAlertView: (any InSigAlertViewProtocol)? {
        didSet {
            print(String(describing: self.overlayQueue))
            if self.activeAlertView == nil {
                self.popNextFromQueue()
            }
        }
    }

    @MainActor public func showAlert<AlertReturnType>(using alertData: any InSigAlertViewProtocol & InSigAlerts.Template<AlertReturnType>) async -> AlertReturnType {
        self.overlayQueue.append(.alert(alertData))
        self.popNextFromQueue()

        let result = await alertData.run()
        assert(result != nil, "This should never be null. Investigate the workflow to see what happened")
        return result!
    }

    @MainActor public func showToast(using toastData: any InSigToastProtocol) {
        self.overlayQueue.append(.toast(toastData))
        self.popNextFromQueue()
    }

    @MainActor public func showShield() {
        withAnimation {
            self.isLoadingShieldActive = true
        }
    }

    @MainActor public func hideShield() {
        withAnimation {
            self.isLoadingShieldActive = false
        }
    }

    private func popNextFromQueue() {
        print("YSJ: Checking alert queue")
        guard !self.overlayQueue.isEmpty else { return }

        switch self.overlayQueue.first {
        case .toast(let toastData):
            guard self.activeToastType == nil else { return }
            self.activeToastType = toastData
            self.overlayQueue.removeFirst()
            print("YSJ: Showing a toast overlay")

        case .alert(let alertData):
            guard self.activeAlertView == nil else { return }
            self.activeAlertView = alertData
            self.overlayQueue.removeFirst()
            print("YSJ: Showing an alert overlay")

        default:
            break
        }
    }
}

enum OverlayTypes {
    case toast(any InSigToastProtocol)
    case alert(any InSigAlertViewProtocol)
}

//
// idea:
//    - Create a new protocol called like alertTemplate or something
//    - alert template has an await function to wait for the alert to finish
//    - alert template has a function to construct the alert view code itself
//        - This function should set it's own return values (somehow)
//    - The caller will pass in a new instance of a class that adheres to the alert template protocol
//    - this class will simply store a reference to it, and then display it

/// This protocol just defines a way for an alert view to be constructed
protocol InSigAlertViewProtocol {
    var title: String { get }

    associatedtype MessageView: View
    @ViewBuilder var message: MessageView { get }

    associatedtype ActionView: View
    @ViewBuilder var actions: ActionView { get }
}

enum InSigAlerts {
    /// This should be the base class of all custom InSigAlerts. It contains the actual function that makes async alerts possible.
    /// Any subclass of `InSigAlertTemplate` needs to define a return type, and also needs to conform to `InSigAlertViewProtocol`
    class Template<ReturnType>: ObservableObject {
        @Published fileprivate var isCompleted: Bool = false
        @Published public var returnValue: ReturnType? = nil {
            didSet {
                if self.returnValue != nil {
                    self.isCompleted = true
                }
            }
        }

        /// Once the alert is instantiated, this function can be used to asynchronously wait until the user responds
        public func run() async -> ReturnType? {
            for await isCompleted in self.$isCompleted.values {
                print("isCompleted in run()? \(isCompleted)")
                if isCompleted {
                    print("returning from run (is completed was true)")
                    return self.returnValue
                }
            }

            fatalError("This should never be reachable")
        }
    }

    /// An alert shown whenever we need to ask the user if they really are sure about switching environments (since it can result in data loss)
    class ForceSwitchEnvAlert: Template<AlertReturnValues.ContinueOrNot>, InSigAlertViewProtocol {
        public var title: String = "Continue switch?"

        @ViewBuilder
        public var actions: some View {
            Button("Don't Switch", role: .cancel) {
                self.returnValue = .stopAction
            }

            Button("Switch anyways", role: .destructive) {
                self.returnValue = .continueAction
            }
        }

        @ViewBuilder
        public var message: some View {
            Text("You are currently offline. Attempting to switch to a different environment without connecting to the current one will permanently delete any un-synced changes")
        }
    }
}

/// Helper types for common return types
enum AlertReturnValues {
    enum ContinueOrNot: Int {
        case continueAction
        case stopAction
    }

    enum Acknowledge: Int {
        case acknowledge
    }

    enum SaveOrCancelOrDontSave: Int {
        case save
        case cancel
        case dontSave
    }
}

protocol InSigToastProtocol {
    associatedtype ToastView: View
    @ViewBuilder var toastView: ToastView { get }
}

/// Defines all the possible toast messages we currently support
enum InSigToasts {
    struct UserStatusChanged: InSigToastProtocol {
        public var userStatus: SignInStatus

        @ViewBuilder
        public var toastView: some View {
            Text(self.userStatus.getText())
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(self.userStatus.getColor())
                .cornerRadius(20.0)
        }
    }

    struct FailedToSwitchEnv: InSigToastProtocol {
        @ViewBuilder
        public var toastView: some View {
            Text("Failed to switch environments")
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(.red)
                .cornerRadius(20.0)
        }
    }

    // Used by RecipeEditor
    struct UnknownSaveError: InSigToastProtocol {
        @ViewBuilder
        public var toastView: some View {
            Text("Failed to save. Check error log")
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(.red)
                .cornerRadius(20.0)
        }
    }

    // Used by RecipeEditor
    struct FixValidationErrors: InSigToastProtocol {
        @ViewBuilder
        public var toastView: some View {
            Text("Fix errors to save")
                .padding(EdgeInsets(top: 10, leading: 15, bottom: 10, trailing: 15))
                .background(.red)
                .cornerRadius(20.0)
        }
    }
}
