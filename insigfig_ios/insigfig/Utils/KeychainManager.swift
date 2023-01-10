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
     * Gets the query data needed for any save/updates
     */
    private static func getUpdateQuery(username: String? = nil, password: Data? = nil) -> [String: Any] {
        // Always require some form of authentication when opening the app
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5
        let access = SecAccessControlCreateWithFlags(nil, // Use the default allocator.
                                                     kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence,
                                                     nil) // Ignore any error.

        // First search for any existing credentials
        var query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecUseAuthenticationContext as String: context,
                                    kSecAttrAccessControl as String: access as Any]
        if let username {
            query[kSecAttrAccount as String] = username
        }

        if let password {
            query[kSecValueData as String] = password
        }

        return query
    }

    private static func getSearchQuery() -> [String: Any] {
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 5
        let query: [String: Any] = [kSecClass as String: kSecClassInternetPassword,
                                    kSecAttrServer as String: "www.tnymnt.com",
                                    kSecMatchLimit as String: kSecMatchLimitOne,
                                    kSecReturnAttributes as String: true,
                                    kSecReturnData as String: true]
        return query
    }

//    /**
//     * Given a username and password, tried to update any existing credentials to the device's Keychain
//     * Returns the status of the update
//     */
//    static func tryUpdateKeychainCredentials(_ username: String, _ password: String) -> OSStatus {
//        let account = username
//        let password = password.data(using: String.Encoding.utf8)!
//
//        let query = KeychainManager.getQuery()
//        let updatedAttributes: [String: Any] = [kSecAttrAccount as String: account,
//                                                kSecValueData as String: password]
//
//        let status = SecItemUpdate(query as CFDictionary, updatedAttributes as CFDictionary)
//        print("Status from update query: \(status)")
//        return status
//    }

    static func tryDeleteOldCredentials(username: String? = nil, password: Data? = nil) {
        let query = KeychainManager.getUpdateQuery(username: username, password: password)
        SecItemDelete(query as CFDictionary)
    }

    /**
     * After a user has been confirmed to be signed in, this function will update device's keychain to store the user's credentials
     * Note that the params (username, password) MUST be valid at this point.
     */
    static func saveCredentialsToKeyChain(_ username: String, _ password: String) -> FieldValidationErrors? {
        // Note to future me:
        // If this starts failing because the username/password is invalid, look into workflows that update the keychain properly: https://developer.apple.com/documentation/security/keychain_services/keychain_items/updating_and_deleting_keychain_items

        // First delete any old username and passwords
        print("username: \(username), password: \(password)")
        KeychainManager.tryDeleteOldCredentials()

        // Could not save it for some reason
        let password = password.data(using: String.Encoding.utf8)!
        let query = KeychainManager.getUpdateQuery(username: username, password: password)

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
        let query = KeychainManager.getSearchQuery()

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
            _ = InSigError(title: "Keychain user credential lookup failed!", msg: "Result: \(result)")
            return false
        }

        let result = KeychainManager.saveCredentialsToKeyChain(username, "")
        if result != nil {
            _ = InSigError(
                title: "Removing user password resulted in an error!",
                msg: "FieldValidationError: \(String(describing: result))"
            )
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
