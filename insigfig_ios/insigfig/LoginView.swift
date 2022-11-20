//
//  Login.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import CoreData
import Foundation
import SwiftUI

struct LoginView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var email: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var workflow: WorkflowType = .login
    @State private var errorMsg: String = ""

    @StateObject
    var kratosClient: KratosClient = .init()

    var body: some View {
        NavigationView {
            Form {
                Section {
                    // Create the three textfields
                    if workflow == .register {
                        createTextField("Email", $email)
                    }
                    createTextField("Username", $username)
                    createTextField("Password", $password)

                    VStack(spacing: 10) {
                        Button(action: formSubmit, label: {
                            Text(workflow.rawValue)
                                .frame(maxWidth: .infinity)
                        })
                        .buttonStyle(.borderedProminent)

                        Button(action: switchWorkflow, label: {
                            Text(getOppositeWorkflow(workflow).rawValue + " instead").frame(maxWidth: .infinity)
                        }).buttonStyle(.borderless)
                    }
                }

                Text(errorMsg)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    func createTextField(_ ghostText: String, _ stateBinding: Binding<String>) -> some View {
        return TextField(
            ghostText,
            text: stateBinding
        )
        .textInputAutocapitalization(.never)
        .disableAutocorrection(true)
        .border(.secondary)
    }

    func formSubmit() {
        NSLog("Submit pressed")
        Task {
            if self.workflow == .login {
                await self.kratosClient.signIn(self.username, self.password)
            }
            if self.workflow == .register {
                await self.kratosClient.register(self.email, self.username, self.password)
            }
            await MainActor.run {
                if let err = kratosClient.errorString {
                    self.errorMsg = "Error: " + err
                    NSLog("errorMsg set to \(errorMsg)")
                } else if let err = kratosClient.errorMessages {
                    self.errorMsg = "Error: \(err)"
                    NSLog("errorMsg set to \(errorMsg)")
                } else {
                    self.errorMsg = KratosClient.session_token ?? "No token found"
                }
            }
        }
    }

    func switchWorkflow() {
        self.workflow = self.getOppositeWorkflow(self.workflow)
    }

    func getOppositeWorkflow(_ flow: WorkflowType) -> WorkflowType {
        if flow == .login {
            return .register
        }
        return .login
    }
}

struct LoginView_Previews: PreviewProvider {
    static var previews: some View {
        LoginView()
    }
}
