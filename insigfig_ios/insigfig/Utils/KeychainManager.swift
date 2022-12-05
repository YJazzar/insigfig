//
//  KeychainManager.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/27/22.
//

import Foundation
import LocalAuthentication // for Face ID

struct KeychainManager {
    /**
     * Given a username and password, tried to update any existing credentials to the device's Keychain
     * Returns the status of the update
     */
    static func tryUpdateKeychainCredentials(_ username: String, _ password: String) -> OSStatus {
        let account = username
        let password = password.data(using: String.Encoding.utf8)!

        // Always require some form of authentication when opening the app
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5
        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        // First search for any existing credentials
        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecAttrAccessControl as String: access as Any,
                                    kSecUseAuthenticationContext as String: context]
        let updatedAttributes: [String: Any] = [kSecAttrAccount as String: account,
                                                kSecValueData as String: password]

        let status = SecItemUpdate(query as CFDictionary, updatedAttributes as CFDictionary)
        print("Status from update query: \(status)")
        return status
    }

    /**
     * After a user has been confirmed to be signed in, this function will update device's keychain to store the user's credentials
     * Note that the params (username, password) MUST be valid at this point.
     */
    static func saveCredentialsToKeyChain(_ username: String, _ password: String) -> FieldValidationErrors? {
        // Note to future me:
        // If this starts failing because the username/password is invalid, look into workflows that update the keychain properly: https://developer.apple.com/documentation/security/keychain_services/keychain_items/updating_and_deleting_keychain_items

        // First search we need to update aany existing creds
        let updateStatus = self.tryUpdateKeychainCredentials(username, password)
        // Could not save it for some reason
        print("The error code we're looking for: ", errSecItemNotFound)
        guard updateStatus == errSecSuccess || updateStatus == errSecItemNotFound else {
            return FieldValidationErrors(type: .root, errorMsg: "Could not update user's credentials. Status: \(updateStatus)")
        }

        // Only save a new entry if nothing was found
        guard updateStatus == errSecItemNotFound else { return nil }

        // Always require some form of authentication when opening the app
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5
        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        let account = username
        let password = password.data(using: String.Encoding.utf8)!
        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrAccount as String: account,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecAttrAccessControl as String: access as Any,
                                    kSecUseAuthenticationContext as String: context,
                                    kSecValueData as String: password]

        let saveStatus = SecItemAdd(query as CFDictionary, nil)
        print("Save status: \(saveStatus)")
        guard saveStatus == errSecSuccess else {
            return FieldValidationErrors(type: .root, errorMsg: "Keychain unhandled error: \(saveStatus)")
        }
        return nil
    }

    /**
     * Runs when the activity is first opened to see if a user can be logged in immediately
     */
    static func searchCredsInKeyChain(_ usernameOut: inout String, _ passwordOut: inout String) -> FieldValidationErrors? {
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
        guard status != errSecItemNotFound else {
            return FieldValidationErrors(type: .root, errorMsg: "No password found: \(status)")
        }
        guard status != errSecUserCanceled else {
            return nil
        }
        guard status == errSecSuccess else {
            return FieldValidationErrors(type: .root, errorMsg: "Keychain unhandled error: \(status)")
        }

        // Extract the data
        guard let existingItem = item as? [String: Any],
              let passwordData = existingItem[kSecValueData as String] as? Data,
              let password = String(data: passwordData, encoding: String.Encoding.utf8),
              let account = existingItem[kSecAttrAccount as String] as? String
        else {
            return FieldValidationErrors(type: .root, errorMsg: "Keychain unexpected password data")
        }

        print("Credentials found from keychain: username: \(account), password: \(password)")
        usernameOut = account
        passwordOut = password
        return nil
    }

    /**
     * Small wrapper function to clear a user's password (also looks up the username before the update)
     * Returns `true` on success, `false` otherwise
     */
    static func clearPassword() -> Bool {
        var username = ""
        var password = ""
        if let result = KeychainManager.searchCredsInKeyChain(&username, &password) {
            print("Keychain user credential lookup failed!: \(result)")
            return false
        }

        let result = KeychainManager.tryUpdateKeychainCredentials(username, "")
        if result != errSecSuccess {
            print("Removing user password resulted in OSStatus of: \(result)")
            return false
        }
        return true
    }

    /**
     * Attempts to delete ALL credentials stored in the app. Returns `true` on success, `false` otherwise
     * Note: Currently untested (opted to clear password only instead)
     */
    static func deleteCredentials() -> Bool {
        // Always require some form of authentication when opening the app
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5
        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        // First search for any existing credentials
        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecAttrAccessControl as String: access as Any,
                                    kSecUseAuthenticationContext as String: context]

        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
