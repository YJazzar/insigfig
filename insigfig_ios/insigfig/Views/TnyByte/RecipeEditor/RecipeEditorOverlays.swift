//
//  RecipeEditorOverlays.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/8/23.
//

import Foundation
import SwiftUI

extension InSigAlerts {
    /// An alert shown whenever we need to ask the user if they really are sure about switching environments (since it can result in data loss)
    class SectionConfirmDelete: Template<AlertReturnValues.ContinueOrNot>, InSigAlertViewProtocol {
        public var title: String = "Continue deleting section?"

        @ViewBuilder
        public var actions: some View {
            Button("Cancel", role: .cancel) {
                self.returnValue = .stopAction
            }

            Button("Delete", role: .destructive) {
                self.returnValue = .continueAction
            }
        }

        @ViewBuilder
        public var message: some View {
            Text("")
        }
    }

    /// An alert shown whenever we need to ask the user if they really are sure about switching environments (since it can result in data loss)
    class CouldNotLoadImageAlert: Template<AlertReturnValues.Acknowledge>, InSigAlertViewProtocol {
        public var title: String = "Could not load image"

        @ViewBuilder
        public var actions: some View {
            Button("Ok") {
                self.returnValue = .acknowledge
            }
        }

        @ViewBuilder
        public var message: some View {
            Text("")
        }
    }

    /// An alert shown whenever we need to ask the user if they really are sure about switching environments (since it can result in data loss)
    class ExitWithoutSaving: Template<AlertReturnValues.SaveOrCancelOrDontSave>, InSigAlertViewProtocol {
        public var title: String = "Exit without saving?"

        @ViewBuilder
        public var actions: some View {
            Button("Save") {
                self.returnValue = .save
            }
            Button("Cancel", role: .cancel) {
                self.returnValue = .cancel
            }
            Button("Don't Save", role: .destructive) {
                self.returnValue = .dontSave
            }
        }

        @ViewBuilder
        public var message: some View {
            Text("")
        }
    }

    /// An alert shown whenever the debug toggle to delete the client device id is being used
    class ContinueDeleteDeviceId: Template<AlertReturnValues.ContinueOrNot>, InSigAlertViewProtocol {
        public var title: String = "Delete client device ID?"

        @ViewBuilder
        public var actions: some View {
            Button("Cancel", role: .cancel) {
                self.returnValue = .stopAction
            }
            Button("Delete", role: .destructive) {
                self.returnValue = .continueAction
            }
        }

        @ViewBuilder
        public var message: some View {
            Text("")
        }
    }
}

