use actix_web::HttpRequest;
use reqwest::header::{self};

use super::{config::get_configuration, request::make_get_request};

const KRATOS_COOKIE: &'static str = "ory_kratos_session";

type DateTime = Option<String>;

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmIV1 {
    pub body: String,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmI {
    pub raw_data: Option<String>, // TODO: remove. Don't rely on this
    pub active: bool,
    pub authenticated_at: DateTime,
    pub expires_at: DateTime,
    pub issued_at: DateTime,
    pub id: String,
    pub identity: KratosIdentity,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosIdentity {
    pub created_at: DateTime,
    pub id: String,
    pub metadata_public: Option<KratosPublicMetadata>,
    pub metadata_admin: Option<KratosAdminMetadata>,
    pub state: Option<String>,
    pub schema_id: Option<String>,
    pub schema_url: Option<String>,
    pub traits: Option<KratosTrait>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosTrait {
    username: Option<String>,
    email: Option<String>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosAdminMetadata {
    pub resources_initialized: Option<bool>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosPublicMetadata {}

pub async fn get_user(req: HttpRequest) -> Option<WhoAmI> {
    // Get the cookie as a string
    let cookie = req.cookie(KRATOS_COOKIE);
    if cookie.is_none() {
        return None;
    }
    let cookie = cookie.unwrap(); // Safe because we checked it's not a None
    let cookie = format!("{:}={:}", KRATOS_COOKIE, cookie.value());

    // Construct the cookie header struct
    let cookie_header = header::HeaderValue::from_str(&cookie);
    if let Err(_e) = cookie_header {
        return None;
    }
    let cookie_header = cookie_header.unwrap(); // Safe because we checked it's not a None

    let mut request_headers = header::HeaderMap::new();
    request_headers.insert(header::COOKIE, cookie_header);

    let kratos_url = format!(
        "{:}/sessions/whoami",
        get_configuration(false).kratos.public_address
    );
    let response = match make_get_request(kratos_url, Some(request_headers)).await {
        Ok(res) => res,
        Err(_) => {
            tracing::error!("Could not request /sessions/whoami from Kratos");
            return None;
        }
    };

    let body = match response.text().await {
        Ok(contents) => contents,
        _ => return None,
    };

    let typed_body: Result<WhoAmI, serde_json::Error> = serde_json::from_str(&body);
    let user_info = match typed_body.ok() {
        Some(mut user) => {
            user.raw_data = Some(body);
            user
        }
        None => return None,
    };

    Some(user_info)
}
