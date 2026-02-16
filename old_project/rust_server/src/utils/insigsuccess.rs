use actix_web::body::BoxBody;
use actix_web::http::header::ContentType;
use actix_web::{HttpResponse, Responder};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use std::time::SystemTime;

// Properties are made public for integration tests. Struct is also deserializable for unit tests
#[derive(Serialize, Deserialize, Debug)]
pub struct InSigSuccess<Generic: Serialize> {
    pub payload: Generic,
    pub time: String,
}
impl<Generic: Serialize> InSigSuccess<Generic> {
    /// Creates a new success json payload
    ///
    /// `message` The message to attach
    pub fn new(payload: Generic) -> InSigSuccess<Generic> {
        let now = SystemTime::now();
        let now: DateTime<Utc> = now.into();
        let now = now.to_rfc3339();

        InSigSuccess { time: now, payload }
    }
}

// impl<Generic: Serialize> fmt::Display for InSigSuccess<Generic> {
//     fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
//         write!(f, "{}", self.payload)
//     }
// }

impl<Generic: Serialize> Responder for InSigSuccess<Generic> {
    type Body = BoxBody;

    fn respond_to(self, _req: &actix_web::HttpRequest) -> HttpResponse<Self::Body> {
        let body = serde_json::to_string(&self).unwrap();

        // Create response and set content type
        HttpResponse::Ok()
            .content_type(ContentType::json())
            .body(body)
    }
}
