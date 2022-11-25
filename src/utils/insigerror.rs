use actix_web::http::{header::ContentType, StatusCode};
use actix_web::{HttpResponse, ResponseError};
use chrono::{DateTime, Utc};
use serde::Serialize;
use std::error::Error;
use std::fmt;
use std::time::SystemTime;

use backtrace::Backtrace;

#[derive(Serialize, Debug)]
pub struct InSigError {
    error_msg: String,
    time: String,
    call_stack: Vec<String>,

    // Not serializable (it's sent as the http packet anyways as a status code)
    #[serde(skip_serializing)]
    code: StatusCode,
}
impl InSigError {
    pub fn new(message: String, code: StatusCode) -> InSigError {
        let now = SystemTime::now();
        let now: DateTime<Utc> = now.into();
        let now = now.to_rfc3339();

        InSigError {
            error_msg: message,
            code,
            time: now,
            call_stack: InSigError::format_backtrace(Backtrace::new()),
        }
    }

    fn format_backtrace(trace: Backtrace) -> Vec<String> {
        let mut trace_vec = Vec::new();
        for trace_line in format!("{:?}", trace).lines() {
            trace_vec.push(trace_line.to_owned());
        }
        trace_vec
    }

    /// Set a custom message (if you want a status code too, use InSigError::new())
    pub fn from_msg(msg: String) -> InSigError {
        InSigError::new(msg, StatusCode::INTERNAL_SERVER_ERROR)
    }

    pub fn from_str(msg: &str) -> InSigError {
        InSigError::new(String::from(msg), StatusCode::INTERNAL_SERVER_ERROR)
    }

    /// Convert a random error to an HTTP Error response
    pub fn from_err(error: Box<dyn Error + Sync + std::marker::Send>) -> InSigError {
        InSigError::new(error.to_string(), StatusCode::INTERNAL_SERVER_ERROR)
    }

    /// Same as InSigError::from_err(), but exposes status code
    pub fn from_err_and_status(
        error: Box<dyn Error + Sync + std::marker::Send>,
        code: StatusCode,
    ) -> InSigError {
        InSigError::new(error.to_string(), code)
    }

    /// Convert anything that implements Display into an http response error
    pub fn from_display(error: impl std::fmt::Display) -> InSigError {
        InSigError::new(error.to_string(), StatusCode::INTERNAL_SERVER_ERROR)
    }
}

impl ResponseError for InSigError {
    fn status_code(&self) -> StatusCode {
        self.code
    }

    fn error_response(&self) -> HttpResponse<actix_web::body::BoxBody> {
        HttpResponse::build(self.status_code())
            .insert_header(ContentType::json())
            .json(self)
    }
}

impl fmt::Display for InSigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.error_msg)
    }
}
