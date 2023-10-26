//
//  KratosTypes.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/19/22.
//

typealias DateTime = String

/**
 * The Kratos Session received once a user successfully logs in or signs up
 * We can assume the user is logged in if we can get this object.s
 * */
struct KratosSession: Decodable {
    var active: Bool?
    var authenticated_at: DateTime? // date time
    var authentication_methods: [KratosAuthMethod]?
    var authenticator_assurance_level: AssuranceLevel?
    var expires_at: DateTime // Date time
    var issued_at: DateTime? // Date time
    var id: String // UUID of the user
    var identity: KratosIdentity? // Represents the Kratos identity
}

/** Received on error (ex: when a whoami requst does not get a session attached to it) */
struct KratosSessionError: Decodable {
    var error: KratosErrorDetails
}

/**
 * Received once the registration flow is completed, and it was successful
 */
struct FlowSuccessComplete: Decodable {
    var session: KratosSession
    var session_token: String
}

/** Represents an identity (aka user account) as reported by Kratos */
struct KratosIdentity: Decodable {
    var created_at: String // Date string
    var id: String
//    var metadata_admin: String
//    var metadata_public: String
    var schema_id: String
    var schema_url: String
    var state_changed_at: String // date time
    var traits: KratosTraits
    var updated_at: String
    var verifiable_addresses: [KratosVerfiableAddress]
    var issued_at: DateTime? // date time
    //   var credentials: never;
    //   var recover_addresses: {
    //       created_at: string; // date time
    //       id: string;
    //       updated_at: string;
    //       value: string;
    //       via: string;
    //   }[];
    //   var state: 'active' | 'inactive';
}

/** Returned on 200 response from login and registration flow setup. Also sometimes returned as an error payload */
struct FlowResponse: Decodable {
    var id: String // UUID4
    var expires_at: DateTime // date time: time in UTC. If expired, a new flow must be created
    var issued_at: DateTime? // date time
    var request_url: String // RequestURL is the initial URL that was requested from Ory Kratos. It can be used to forward information contained in the URL's path or query for example.
    var created_at: DateTime? // date time
    var refresh: Bool? // Whether this login flow should enforce re-authentication
    var requested_aal: AssuranceLevel?
    var return_to: String?
    var updated_at: String? // date time
    var type: String // 'api' | 'browser';
    // swiftlint: disable identifier_name
    var ui: KratosUIDef
    // swiftlint: enable identifier_name
    //    active?: 'password' | 'totp' | 'oidc' | 'webauthn' | 'lookup_secret';
}

/** The request body to send when registering a new user */
struct KratosRegistrationRequestBody: Decodable, Encodable {
    let csrf_token: String
    let method: AuthMethodTypes
    let password: String
    let traits: KratosTraits
}

struct KratosLoginRequestBody: Decodable, Encodable {
    let csrf_token: String
    let method: AuthMethodTypes
    let password: String
    let identifier: String
}

struct KratosUIDef: Decodable {
    let action: String
    let method: String // = "POST"
    let messages: [KratosUiText]?
    let nodes: [KratosUINode]
}

struct KratosUiText: Decodable {
    let text: String
    let context: KratosUiTextContext?
    let id: Int
    let type: String
}

struct KratosUINode: Decodable {
    let attributes: KratosUiNodeAttr
    let group: String
    let messages: [KratosUiText]?
    // let meta -> the field's user friendly display name
    // let type -> DOM node equivalent tag type
}

struct KratosUiNodeAttr: Decodable {
    let name: String
    let value: String?
}

struct KratosUiTextContext: Decodable {
    let reason: String?
}

struct KratosErrorDetails: Decodable {
    var code: Int
    var status: String
    var reason: String
    var message: String
}

struct KratosAuthMethod: Decodable {
    // swiftlint: disable identifier_name
    var aal: AssuranceLevel?
    // swiftlint: enable identifier_name
    var completed_at: DateTime
    var method: AuthMethodTypes?
}

struct KratosTraits: Decodable, Encodable {
    var username: String
    var email: String
}

struct KratosVerfiableAddress: Decodable {
    var created_at: DateTime // date time
    var id: String
    var status: String?
    var updated_at: DateTime // date time
    var value: String // the actual email
    var verified: Bool?
    // swiftlint: disable identifier_name
    var via: String
    // swiftlint: enable identifier_name
}

enum AssuranceLevel: String, Decodable {
    case aal0
    case aal1
    case aal2
    case aal3
}

enum AuthMethodTypes: String, Decodable, Encodable {
    case link_recovery
    case password
    case totp
    case oidc
    case webauthn
    case lookup_secret
    case legacy_session = "v0.6_legacy_session"
}
