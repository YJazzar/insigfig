//
//  Settings.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/4/22.
//

import SwiftUI

struct SettingsView: View {
    @State private var alertTitle: String = ""
    @State private var alertMessage: (() -> Text)?
    @State private var showAlert: Bool = false

    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var inSigSession: InSigSession

    var body: some View {
        NavigationView {
            NavigationStack {
                Form {
                    Section("App Settings") {
                        Toggle("Enable auto-login", isOn: self.$inSigSession.userSettings.enableAutoLogin)
                    }
                    
                    Section("Account") {
                        Button(action: self.inSigSession.userSettings.clearUserSettings, label: self.getText("Reset settings", .orange))
                        Button(action: self.logOut, label: self.getText("Logout", .red))
                        Button(action: self.logOutAndClearCredentials, label: self.getText("Logout permanently", .red))
                    }
                    
                    EnvironmentPickerView()
                    
                    Section("Activities") {
                        NavigationLink(destination: {
                            InSigLogView()
                        }, label: {
                            Label("Log viewer", systemImage: "doc.text")
                        })
                        
                        NavigationLink(destination: {
                            InSigNetworkPacketsView()
                        }, label: {
                            Label("Network log", systemImage: "arrow.down.left.arrow.up.right")

                        })
                        
                        NavigationLink(destination: {
                            InSigErrorView()
                        }, label: {
                            Label("Error log", systemImage: "exclamationmark.octagon.fill")
                                .foregroundStyle(.red)
                                .symbolRenderingMode(.hierarchical)
                        })

                        NavigationLink(destination: {
                            TnySyncView()
                        }, label: {
                            Label("Sync Center", systemImage: "arrow.triangle.2.circlepath")
                        })
                    }
                    
                    Section("Debug Actions") {
                        Button("Clear Client Device ID", role: .destructive) {
                            Task {
                                let action = await self.inSigSession.inSigOverlays.showAlert(using: InSigAlerts.ContinueDeleteDeviceId())
                                guard action == .continueAction else { return }
                                
                                await self.viewContext.perform {
                                    CoreDataUtils.deleteEntity(self.viewContext, using: DeviceSyncState.fetchRequest())
                                    CoreDataUtils.safeSaveChanges(self.viewContext)
                                }
                            }
                        }
                        
                        Button("Download from server") {
                            Task {
                                await self.inSigSession.syncEngine.requestUpdatesFromServer(.all)
                            }
                        }
                        
                        Button("Upload from server") {
                            Task {
                                await self.inSigSession.syncEngine.sendChangesToServer(.all)
                            }
                        }
                    }
                    
                    Button("Test alert") {
                        Task {
                            var ret = await self.inSigSession.inSigOverlays.showAlert(using: InSigAlerts.ForceSwitchEnvAlert())
                            ret = await self.inSigSession.inSigOverlays.showAlert(using: InSigAlerts.ForceSwitchEnvAlert())
                            ret = await self.inSigSession.inSigOverlays.showAlert(using: InSigAlerts.ForceSwitchEnvAlert())
                            ret = await self.inSigSession.inSigOverlays.showAlert(using: InSigAlerts.ForceSwitchEnvAlert())
                            print("alert returned: \(String(describing: ret))")
                        }
                    }
                    
                    Button("Test status toast") {
                        self.inSigSession.inSigOverlays.showToast(using: InSigToasts.UserStatusChanged(userStatus: self.inSigSession.userState.status))
                        self.inSigSession.inSigOverlays.showToast(using: InSigToasts.FailedToSwitchEnv())
                        self.inSigSession.inSigOverlays.showToast(using: InSigToasts.UserStatusChanged(userStatus: self.inSigSession.userState.status))
                    }
                    
                    Button("Test loading shield") {
                        self.inSigSession.inSigOverlays.showShield()
                        
                        TaskHelper.background(delay: 2, background: {}) {
                            self.inSigSession.inSigOverlays.hideShield()
                        }
                    }
                }
                .alert(self.alertTitle, isPresented: self.$showAlert, actions: {}, message: self.alertMessage ?? self.getText(""))
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
            }
        }.navigationViewStyle(StackNavigationViewStyle())
    }

    /** Clears credentials from Keychain then logs out. */
    func logOutAndClearCredentials() {
        print("Clicked")
        if !KeychainManager.clearPassword(forEnv: self.inSigSession.envManager.activeEnvironment) {
            self.alertTitle = "Error"
            self.alertMessage = self.getText("Could not delete your password from your Keychain")
            self.showAlert = true
        } else {
            self.inSigSession.userState.setStatus(to: .notSignedIn) // Triggers view re-rendering back to LoginView (look into insigfigApp.swift)
        }
    }

    /** Logs user out */
    func logOut() {
        self.inSigSession.userState.setStatus(to: .notSignedIn)
    }

    /** Creates a Text() View from a string */
    func getText(_ content: String, _ color: Color? = nil) -> () -> Text {
        func generator() -> Text {
            Text(content).foregroundColor(color ?? .primary)
        }
        return generator
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        return SettingsView()
            .environmentObject(InSigSession())
    }
}
