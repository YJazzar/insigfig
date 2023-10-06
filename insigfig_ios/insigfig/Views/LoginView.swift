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

    @EnvironmentObject var inSigSession: InSigSession
    @EnvironmentObject var server: ServerConnection

    var body: some View {
        VStack(spacing: 0) {
            Form {
                EnvironmentPickerView() // Note: I can't put this here till I figure out syncing with a non-authenticated user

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
                    }
                }

                if self.inSigSession.userState.status == .autoSignInDisabled {
                    Section(footer:
                        Button(action: {
                            self.inSigSession.userState.status = .offlineOnly
                        }, label: {
                            Text("Trust me bro... I have a legit account").frame(maxWidth: .infinity)
                        })
                        .buttonStyle(.borderedProminent)
                        .tint(.red)

                        .disabled(self.isLoading)
                    ) {
                        EmptyView()
                    }.listRowInsets(EdgeInsets())
                }
            }

        }.alertPatched(isPresented: $showAlert) {
            Alert(
                title: Text("An error occurred"),
                message: Text("Your user resources failed to initialize. Check if the server or blob server are running properly and try again later"),
                primaryButton: .default(Text("Try again now")) {
                    self.isLoading = true
                    Task {
                        await self.runPostRegHook()
                    }
                },
                secondaryButton: .destructive(Text("Continue anyways")) {
                    self.isLoading = true
                    Task {
                        await self.switchViewIfSuccess()
                    }
                }
            )
        }
        .onAppear { self.checkAutoLogin() }
    }

    func checkAutoLogin() {
        _ = KeychainManager.searchCredsInKeyChain(&self.username, &self.password)

        // Only auto-login if autoSignInNotStarted
        if self.inSigSession.userState.status != .autoSignInNotStarted {
            return
        }

        // Double check user setting haven't disabled auto-login
        if !self.inSigSession.userSettings.enableAutoLogin {
            self.inSigSession.userState.status = .autoSignInDisabled
            return
        }

        // After 2 seconds, if we're still pending authentication, assume the server is offline
//        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
//            if self.userInfo.status == .pendingAutoSignIn {
//                self.userInfo.status = .offlineOnly
//            }
//        }

        if self.username != "", self.password != "" {
            self.inSigSession.userState.status = .pendingAutoSignIn

            let usernameClone = self.username, passwordClone = self.password
            Task { [usernameClone, passwordClone] in
                // Start the async authentication
                await self.inSigSession.kratosClient.signIn(usernameClone, passwordClone)
                if self.inSigSession.kratosClient.session_token != nil {
                    await MainActor.run {
                        self.inSigSession.userState.status = .authenticated
                    }
                } else if self.inSigSession.kratosClient.session_token == nil, self.inSigSession.kratosClient.isServerOffline {
                    await MainActor.run {
                        self.inSigSession.userState.status = .offlineOnly
                    }
                } else { // Assume something went wrong with signing in
                    await MainActor.run {
                        self.inSigSession.userState.status = .notSignedIn
                    }
                }
            }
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
            let validationErrArr = self.inSigSession.kratosClient.errorMessages
            let errsToDisplay: [FieldValidationErrors] = validationErrArr.filter { $0.type == type }

            ForEach(errsToDisplay, id: \.errorMsg) { msg in
                Text(msg.errorMsg).fontWeight(.light)
                    .font(.footnote)
                    .foregroundColor(Color.red)
                    .listRowSeparator(.hidden)
            }
        }
    }

    func formSubmit() {
        NSLog("Submit pressed")
        self.isLoading = true
        self.inSigSession.kratosClient.errorMessages = []

        Task {
            if self.workflow == .login {
                await self.inSigSession.kratosClient.signIn(self.username, self.password)
                await self.switchViewIfSuccess()
            }

            if self.workflow == .register {
                // Register and run post reg hooks
                await self.inSigSession.kratosClient.register(self.email, self.username, self.password)
                if self.inSigSession.kratosClient.errorMessages.count == 0 {
                    await self.runPostRegHook()
                }

                // Else if an error happened:
                else {
                    self.isLoading = false
                }
            }
        }
    }

    func runPostRegHook() async {
        let afterRegHook: InSigResult<String> = await self.server.sendPostReq(.afterRegistrationHook)
        switch afterRegHook {
        case .success(let success):
            self.showAlert = false
            await self.switchViewIfSuccess()
            print(success)
        case .failure(let err):
            self.showAlert = true
            self.isLoading = false
            self.alertMessage = err.title ?? ""
        }
    }

    /**
     * If a valid session was created, then we'll save the password to the keychain (if needed) and set the correct flags for the parent view to switch to the correct view
     */
    func switchViewIfSuccess() async {
        // If we had confirmation that the creds were correct authenticated
        if self.inSigSession.kratosClient.session_token != nil, !self.showAlert {
            let result = KeychainManager.saveCredentialsToKeyChain(self.username, self.password)
            if let err = result {
                self.inSigSession.kratosClient.errorMessages.append(err)
                print("User was authenticated, but couldn't save their creds to Keychain: \(err.errorMsg)")
            }

            await MainActor.run {
                self.isLoading = false
                self.inSigSession.userState.status = .authenticated
            }
            return
        }
        await MainActor.run {
            self.isLoading = false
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
            .environmentObject(InSigSession())
    }
}
