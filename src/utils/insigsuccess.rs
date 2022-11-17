use actix_web::body::BoxBody;
use actix_web::http::header::ContentType;
use actix_web::{HttpResponse, Responder};
use serde::Serialize;
use std::fmt;
use std::time::SystemTime;

#[derive(Serialize, Debug)]
pub struct InSigSuccess {
    msg: String,
    time: SystemTime,
}
impl InSigSuccess {
    pub fn new(message: String) -> InSigSuccess {
        InSigSuccess {
            msg: message,
            time: SystemTime::now(),
        }
    }

    pub fn from_str(msg: &str) -> InSigSuccess {
        InSigSuccess::new(String::from(msg))
    }
}

impl fmt::Display for InSigSuccess {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.msg)
    }
}

impl Responder for InSigSuccess {
    type Body = BoxBody;

    fn respond_to(self, _req: &actix_web::HttpRequest) -> HttpResponse<Self::Body> {
        let body = serde_json::to_string(&self).unwrap();

        // Create response and set content type
        HttpResponse::Ok()
            .content_type(ContentType::json())
            .body(body)
    }
}
