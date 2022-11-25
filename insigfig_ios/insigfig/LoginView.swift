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
    @State private var isLoading: Bool = false

    @StateObject
    var kratosClient: KratosClient = .init()

    @Binding var isSignedIn: Bool

    var body: some View {
        NavigationView {
            Form {
                Section {
                    // Create the three textfields
                    if workflow == .register {
                        createTextField("Email", $email, .email)
                    }
                    createTextField("Username", $username, .username)

                    createTextField("Password", $password, .password)

                    getTextError(.root)

                    VStack(spacing: 10) {
                        Button(action: formSubmit, label: {
                            if isLoading {
                                ProgressView().frame(maxWidth: .infinity)
                            } else {
                                Text(workflow.rawValue)
                                    .frame(maxWidth: .infinity)
                            }
                        })
                        .buttonStyle(.borderedProminent).disabled(self.isLoading)

                        Button(action: switchWorkflow, label: {
                            Text(getOppositeWorkflow(workflow).rawValue + " instead").frame(maxWidth: .infinity)

                        }).buttonStyle(.borderless).disabled(self.isLoading)

                        getTextError(.root)
                    }
                }
            }
        }
    }

    func createTextField(_ ghostText: String, _ stateBinding: Binding<String>, _ type: FieldValidationErrorType) -> some View {
        return VStack {
            TextField(
                ghostText,
                text: stateBinding
            )
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .border(.secondary)

            getTextError(type)
        }
    }

    func getTextError(_ type: FieldValidationErrorType) -> some View {
        return Group {
            if let errorMsg = self.kratosClient.errorMessages.first(where: { $0.type == type }) {
                ForEach(errorMsg.errors, id: \.self) {
                    msg in
                    Text(msg).fontWeight(.light)
                        .font(.footnote)
                        .foregroundColor(Color.red)
                        .listRowSeparator(.hidden)
                }
            }
        }
    }

    func formSubmit() {
        NSLog("Submit pressed")
        self.isLoading = true
        Task {
            if self.workflow == .login {
                await self.kratosClient.signIn(self.username, self.password)
            }

            if self.workflow == .register {
                // await self.kratosClient.register(self.email, self.username, self.password)
                let data = await Server.sendPostReq(.afterRegistrationHook)
                NSLog("post reg hook result: \(data)")
            }

            if KratosClient.session_token != "" {
                await MainActor.run {
                    self.isLoading = false
                    self.isSignedIn = true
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
        LoginView(isSignedIn: .constant(false))
    }
}
