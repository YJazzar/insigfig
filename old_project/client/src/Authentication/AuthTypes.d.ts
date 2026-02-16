import { Kratos } from '../../config/Kratos';

// Received once the registration flow is completed, and it was successful
interface FlowSuccessComplete {
    session: KratosSession;
}

// Data we expect the react form to have filled out
interface RegisterFormData {
    username: string; 
    password: string;
    email: string;
}

interface LoginFormData {
    username: string;
    password: string;
}

type AssuranceLevel = 'aal0' | 'aal1' | 'aal2' | 'aal3';

/** 
 * The Kratos Session received once a user successfully logs in or signs up 
 * We can assume the user is logged in if we can get this object.
 * */
interface KratosSession {
    active?: boolean;
    authenticated_at?: string; //date time
    authentication_methods?: {
        aal: AssuranceLevel;
        completed_at: string;
        method:
            | 'link_recovery'
            | 'password'
            | 'totp'
            | 'oidc'
            | 'webauthn'
            | 'lookup_secret'
            | 'v0.6_legacy_session';
    }[];
    authenticator_assurance_level: AssuranceLevel;
    expires_at: string; // Date time
    issued_at: string; // Date time
    id: string; // UUID of the user
    identity: KratosIdentity; // Represents the Kratos identity
}

interface KratosIdentity {
    created_at: string; // Date string
    credentials: never;
    id: string;
    metadata_admin: unknown;
    metadata_public: unknown;
    recover_addresses: {
        created_at: string; // date time
        id: string;
        updated_at: string;
        value: string;
        via: string;
    }[];
    schema_id: string;
    schema_url: string;
    state: 'active' | 'inactive';
    state_changed_at: string; // date time
    traits: {
        username: string;
        email: string;
    };
    updated_at: string;
    verifiable_addresses: {
        created_at: string; // date time
        id: string;
        status: string;
        updated_at: string; // date time
        value: string; // the actual email
        verified: boolean; // date time
        via: string;
    }[];
    issued_at: string; // date time
}

// Returned on 200 response from login and registration flow setup. Also sometimes returned as an error payload
interface FlowResponse {
    id: string; // UUID4
    expires_at: string; // date time: time in UTC. If expired, a new flow must be created
    issued_at: string; // date time
    request_url: string; // RequestURL is the initial URL that was requested from Ory Kratos. It can be used to forward information contained in the URL's path or query for example.
    type: 'api' | 'browser';
    ui: KratosUIDef;

    active?: 'password' | 'totp' | 'oidc' | 'webauthn' | 'lookup_secret';
    created_at?: string; // date time
    refresh?: boolean; // Whether this login flow should enforce re-authentication
    requested_aal?: AssuranceLevel;
    return_to?: string;
    updated_at?: string; // date time
}

interface KratosUIDef {
    action: string; // The URL to submit the form to
    method: 'POST'; // Maybe there are other methods, but this is what we'll be using it for

    messages?: KratosUiText[];
    nodes: KratosUINode[];
}

interface KratosUINode {
    attributes: { name: 'csrf_token' | string; value: string }; // Use this to find the csrf_token
    group: 'default' | 'password' | 'oidc' | 'profile' | 'link' | 'totp' | 'lookup_secret' | 'webauthn';
    messages: KratosUiText[];
    meta: { label: KratosUiText }; // The field's label
    type: 'text' | 'input' | 'img' | 'a' | 'script';
}

interface KratosUiText {
    text: string; // Actual text to display
    context?: {
        reason?: string;
    };
    id: number;
    type: string;
}

interface KratosGenericError {
    error: {
        message: string; // The error message
        id?: number; // Error ID
        code?: number;
        debug?: string;
        details?: never;
        reason?: string; // Human readable error message
        request?: string; // request ID, often a UUID
        status?: string; // The status description
    };
}

interface StartLogout {}
