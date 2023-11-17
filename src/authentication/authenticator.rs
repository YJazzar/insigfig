use actix_web::{web::Data, HttpRequest};
use reqwest::header::{self};

use crate::{
    authentication::auth_types::KratosIdentity,
    core::config::ApplicationConfig,
    utils::{insigerror::InSigError, request_helper::RequestHelper},
};

use super::auth_types::WhoAmI;

const KRATOS_COOKIE: &str = "ory_kratos_session";
const KRATOS_SESSION_TOKEN: &str = "x-session-token";
const KRATOS_USE_GUEST_USER: &str = "use-guest-user";

pub async fn get_user(
    req: &HttpRequest,
    config: Data<ApplicationConfig>,
) -> Result<WhoAmI, InSigError> {
    if let Some(guest_user) = get_is_guest_user(req) {
        return Ok(guest_user);
    }

    let (from_cookie, session_token) = get_session_token(req);
    let session_token = match session_token {
        Some(val) => val,
        None => return Err(get_no_user_error()),
    };
    let cookie_or_header_val = if from_cookie {
        format!("{:}={:}", KRATOS_COOKIE, session_token)
    } else {
        session_token
    };

    let mut request_headers = header::HeaderMap::new();

    // Construct the cookie header struct
    let header_val = header::HeaderValue::from_str(&cookie_or_header_val);
    if let Err(_e) = header_val {
        return Err(get_no_user_error());
    }
    let header_val = header_val.unwrap(); // Safe because we checked it's not a None

    if from_cookie {
        request_headers.insert(header::COOKIE, header_val);
    } else {
        request_headers.insert(KRATOS_SESSION_TOKEN, header_val);
    }

    let kratos_url = format!("{:}/sessions/whoami", config.kratos.public_address);
    let response = match RequestHelper::make_get_request(kratos_url, Some(request_headers)).await {
        Ok(res) => res,
        Err(_) => {
            tracing::error!("Could not request /sessions/whoami from Kratos");
            return Err(get_no_user_error());
        }
    };

    let body = match response.text().await {
        Ok(contents) => contents,
        _ => return Err(get_no_user_error()),
    };
    println!("{:#?}", body);

    let typed_body: Result<WhoAmI, serde_json::Error> = serde_json::from_str(&body);
    let user_info = match typed_body.ok() {
        Some(mut user) => {
            // user.raw_data = Some(body);
            user
        }
        None => return Err(get_no_user_error()),
    };

    Ok(user_info)
}

/// Returns a tuple `(from_cookie, session_token)`
/// `from_cookie`: If the session token was extracted from the request's cookies. False if found in headers instead
/// `session_token`: The Kratos token
fn get_session_token(req: &HttpRequest) -> (bool, Option<String>) {
    // Check if the session was passed in using a cookie
    if let Some(found_cookie) = req.cookie(KRATOS_COOKIE) {
        return (true, Some(found_cookie.value().to_owned()));
    }

    // Check if it was passed in a header instead
    if let Some(found_header) = req.headers().get(KRATOS_SESSION_TOKEN) {
        if let Ok(token) = found_header.to_str() {
            return (false, Some(token.to_owned()));
        }
    }

    (false, None)
}

// #[cfg(not(test))]
// fn get_is_guest_user(_req: &HttpRequest) -> Option<WhoAmI> {
//     None
// }

// #[cfg(test)]
fn get_is_guest_user(req: &HttpRequest) -> Option<WhoAmI> {
    // Check if the guest user flag was passed in using the packet's headers
    if req.headers().get(KRATOS_USE_GUEST_USER).is_some() {
        return Some(WhoAmI {
            // raw_data: None,
            active: true,
            authenticated_at: None,
            expires_at: None,
            issued_at: None,
            id: "guest_user_id".to_owned(),
            identity: KratosIdentity {
                created_at: None,
                id: "guest_user_id".to_owned(),
                metadata_public: None,
                metadata_admin: None,
                state: None,
                schema_id: None,
                schema_url: None,
                traits: None,
            },
        });
    }

    None
}

fn get_no_user_error() -> InSigError {
    InSigError::build("No user found").msg("Try logging out then logging back in")
}
