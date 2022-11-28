//
//  Login.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import CoreData
import Foundation
import SwiftUI

struct Credentials {
    var username: String
    var password: String
}

enum KeychainError: Error {
    case noPassword
    case unexpectedPasswordData
    case unhandledError(status: OSStatus)
}

struct LoginView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @State private var email: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var workflow: WorkflowType = .login
    @State private var errorMsg: String = ""
    @State private var isLoading: Bool = false
    @State private var showAlert: Bool = false
    @State private var alertMessage: String = ""

    @StateObject
    var kratosClient: KratosClient = .init()

    @Binding var isSignedIn: SignInStatus

    var body: some View {
        Form {
            Section {
                // Create the three textfields
                if workflow == .register {
                    createTextField("Email", $email, .email)
                }
                createTextField("Username", $username, .username)

                createTextField("Password", $password, .password, hideChars: true)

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

                    Button(action: {
                        var u: String = "", p: String = ""
                        let result = KeychainManager.searchCredsInKeyChain(&u, &p)
                        if let err = result { kratosClient.errorMessages.append(err) }
                        print("username: '\(u)', password: '\(p)'")
                    }, label: {
                        Text("test search button").frame(maxWidth: .infinity)

                    }).buttonStyle(.borderless).disabled(self.isLoading)

                    Button(action: { let result = KeychainManager.saveCredentialsToKeyChain(self.username, self.password)
                        if let err = result { kratosClient.errorMessages.append(err) }
                    }, label: {
                        Text("test save button").frame(maxWidth: .infinity)

                    }).buttonStyle(.borderless).disabled(self.isLoading)

                    Text("status: \(self.isSignedIn.rawValue)")

                }.alert(isPresented: $showAlert) {
                    Alert(title: Text("An error occurred"), message: Text("Your user resources failed to initialize. Check if the server or blob server are running properly and try again later"), dismissButton: .default(Text("Try again now")) {
                        Task {
                            await self.runPostRegHook()
                        }
                    })
                }
            }.onAppear { let _ = KeychainManager.searchCredsInKeyChain(&self.username, &self.password) }
        }
    }

    /** Creates the actual text field (username/password/email  entry) and the accompanying text error message */
    func createTextField(_ ghostText: String, _ stateBinding: Binding<String>, _ type: FieldValidationErrorType, hideChars isPassword: Bool = false) -> some View {
        return VStack {
            if isPassword {
                SecureField(
                    ghostText,
                    text: stateBinding
                )
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            } else {
                TextField(
                    ghostText,
                    text: stateBinding
                )
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
            }

            getTextError(type)
        }
    }

    func getTextError(_ type: FieldValidationErrorType) -> some View {
        return Group {
            if let validationErrArr = self.kratosClient.errorMessages {
                let errsToDisplay: [FieldValidationErrors] = validationErrArr.filter { $0.type == type }

                ForEach(errsToDisplay, id: \.errorMsg) { msg in
                    Text(msg.errorMsg).fontWeight(.light)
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
        self.kratosClient.errorMessages = []

        Task {
            if self.workflow == .login {
                await self.kratosClient.signIn(self.username, self.password)
                await self.switchViewIfSuccess()
            }

            if self.workflow == .register {
                await self.kratosClient.register(self.email, self.username, self.password)
                if self.kratosClient.errorMessages.count == 0 {
                    await self.runPostRegHook()
                }
            }
        }
    }

    func runPostRegHook() async {
        switch await Server.sendPostReq(.afterRegistrationHook) {
        case .success(let success):
            self.showAlert = false
            await self.switchViewIfSuccess()
            print(success)
        case .failure(let err):
            self.showAlert = true
            self.isLoading = false
            self.alertMessage = err.error_msg
        }
    }

    /**
     * If a valid session was created, then we'll save the password to the keychain (if needed) and set the correct flags for the parent view to switch to the correct view
     */
    func switchViewIfSuccess() async {
        // If we had confirmation that the creds were correct authenticated
        if KratosClient.session_token != nil, !self.showAlert {
            let result = KeychainManager.saveCredentialsToKeyChain(self.username, self.password)
            if let err = result {
                self.kratosClient.errorMessages.append(err)
                print("User was authenticated, but couldn't save their creds to Keychain: \(err.errorMsg)")
            }

            await MainActor.run {
                self.isLoading = false
                self.isSignedIn = .authenticated
            }
            return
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
        LoginView(isSignedIn: .constant(.notSignedIn))
    }
}
