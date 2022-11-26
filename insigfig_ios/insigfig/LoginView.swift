//
//  Login.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/17/22.
//

import CoreData
import Foundation
import LocalAuthentication // for Face ID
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

                        Button(action: searchCredsInKeyChain, label: {
                            Text("test search button").frame(maxWidth: .infinity)

                        }).buttonStyle(.borderless).disabled(self.isLoading)

                    }.alert(isPresented: $showAlert) {
                        Alert(title: Text("An error occurred"), message: Text("Your user resources failed to initialize. Check if the server or blob server are running properly and try again later"), dismissButton: .default(Text("Try again now")) {
                            Task {
                                await self.runPostRegHook()
                            }
                        })
                    }
                }.onAppear(perform: self.searchCredsInKeyChain)
            }
        }
    }

    func createTextField(_ ghostText: String, _ stateBinding: Binding<String>, _ type: FieldValidationErrorType, hideChars isPassword: Bool = false) -> some View {
        return VStack {
            if isPassword {
                SecureField(
                    ghostText,
                    text: stateBinding
                )
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
//                .border(.secondary)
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
            /**
             if let errorMsg = self.kratosClient.errorMessages.forEach { errorMsg in
                 if errorMsg.type == type {
                     ForEach(errorMsg.errors, id: \.self) {
                         msg in
                         Text(msg).fontWeight(.light)
                             .font(.footnote)
                             .foregroundColor(Color.red)
                             .listRowSeparator(.hidden)
                     }
                 }
             }
             */
            if let errorMsg = self.kratosClient.errorMessages.first(where: { $0.type == type }) {
                ForEach(errorMsg.errors, id: \.self) {
                    msg in
                    Text(msg).fontWeight(.light)
                        .font(.footnote)
                        .foregroundColor(Color.red)
                        .listRowSeparator(.hidden)
                }
            }

            if type == .root, let errorMsg = self.kratosClient.errorMessages.last(where: { $0.type == type }) {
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
//        self.isLoading = true
        self.kratosClient.errorMessages = []
        self.saveCredentialsToKeyChain(self.username, self.password)
        return;

        Task {
            if self.workflow == .login {
                await self.kratosClient.signIn(self.username, self.password)
            }

            if self.workflow == .register {
                await self.kratosClient.register(self.email, self.username, self.password)
                if self.kratosClient.errorMessages.count == 0 {
                    await self.runPostRegHook()
                }
            }

            // TODO: uncomment self.saveCredentialsToKeyChain(self.username, self.password)

            await self.switchViewIfSuccess()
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
            self.alertMessage = err.error_msg
        }
    }

    func switchViewIfSuccess() async {
        if KratosClient.session_token != "", !self.showAlert {
            await MainActor.run {
                self.isLoading = false
                self.isSignedIn = true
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

    func saveCredentialsToKeyChain(_ username: String, _ password: String) {
        // Not to future me:
        // If this starts failing because the username/password is invalid, look into workflows that update the keychain properly: https://developer.apple.com/documentation/security/keychain_services/keychain_items/updating_and_deleting_keychain_items
        let account = username
        let password = password.data(using: String.Encoding.utf8)!
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 0

//        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
//                                    kSecAttrAccount as String: account,
//                                    kSecAttrServer as String: "www.tnymnt.com",
//                                    kSecValueData as String: password,
//                                    kSecAttrAccessControl as String: access as Any,
//                                    kSecUseAuthenticationContext as String: context]

        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrAccount as String: account,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecAttrAccessControl as String: access as Any,
                                    kSecUseAuthenticationContext as String: context,
                                    kSecValueData as String: password]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { self.kratosClient.errorMessages.append(FieldValidationErrors(type: .root, errors: ["Keychain unhandled error: \(status)"])); return }
    }

    func searchCredsInKeyChain() {
        var context = LAContext()
        context.localizedCancelTitle = "Enter Username/Password"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            print(error?.localizedDescription ?? "Can't evaluate policy")

            // Fall back to a asking for username and password.
            return
        }

        Task {
            do {
                try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Log in to your account")
//        self.actuallySearchKeychain()
            } catch {
                print(error.localizedDescription)

                // Fall back to a asking for username and password.
            }
        }
    }

    func actuallySearchKeychain() {
        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5

        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecMatchLimit as String: kSecMatchLimitOne,
                                    kSecReturnAttributes as String: true,
                                    kSecReturnData as String: true]

        // Search the keychain
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status != errSecItemNotFound else { self.kratosClient.errorMessages.append(FieldValidationErrors(type: .root, errors: ["No password found: \(status)"])); return }
        guard status == errSecSuccess else { self.kratosClient.errorMessages.append(FieldValidationErrors(type: .root, errors: ["Keychain unhandled error: \(status)"])); return }

        // Extract the data
        guard let existingItem = item as? [String: Any],
              let passwordData = existingItem[kSecValueData as String] as? Data,
              let password = String(data: passwordData, encoding: String.Encoding.utf8),
              let account = existingItem[kSecAttrAccount as String] as? String
        else {
            self.kratosClient.errorMessages.append(FieldValidationErrors(type: .root, errors: ["Keychain unexpected password data"])); return
        }

        print("Credentials found from keychain: username: \(account), password: \(password)")
        self.username = account
        self.password = password
    }
}

struct LoginView_Previews: PreviewProvider {
    static var previews: some View {
        LoginView(isSignedIn: .constant(false))
    }
}
