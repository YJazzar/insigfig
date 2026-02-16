use actix_web::http::{header::ContentType, StatusCode};
use actix_web::{HttpResponse, ResponseError};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

use std::fmt;
use std::time::SystemTime;

use backtrace::Backtrace;

type WrappedError = anyhow::Error; //Box<dyn Error + Sync + std::marker::Send>;

#[derive(Serialize, Deserialize)]
pub struct InSigError {
    time: String,
    title: String,             // The title for the error
    msg: Option<String>,       // A secondary message, possibly with steps on how to fix the error
    inner_err: Option<String>, // If an error was thrown by something and an error object was received, then it will be formatted into a string here
    call_stack: Vec<String>,

    // Not serializable (it's sent as the http packet anyways as a status code)
    #[serde(skip_serializing, skip_deserializing)]
    code: StatusCode,
}
impl InSigError {
    /// Basic constructor with all properties
    /// if code is None, the default will be used (HTTP 500): StatusCode::INTERNAL_SERVER_ERROR
    pub fn new(
        title: String,
        msg: Option<String>,
        inner_err: Option<WrappedError>,
        code: Option<StatusCode>,
    ) -> InSigError {
        let now = SystemTime::now();
        let now: DateTime<Utc> = now.into();
        let now = now.to_rfc3339();

        let formatted_inner_err = Some(format!("{:?}", inner_err));
        let http_code = code.unwrap_or(StatusCode::INTERNAL_SERVER_ERROR);
        // let formatted_inner_err = inner_err.map(|error| error.to_string());

        InSigError {
            title,
            msg,
            code: http_code,
            time: now,
            inner_err: formatted_inner_err,
            call_stack: InSigError::generate_backtrace(Backtrace::new()),
        }
    }

    fn generate_backtrace(trace: Backtrace) -> Vec<String> {
        let mut trace_vec = Vec::new();
        for trace_line in format!("{:?}", trace).lines() {
            trace_vec.push(trace_line.to_owned());
        }
        trace_vec
    }

    pub fn simple<S1: AsRef<str>, S2: AsRef<str>>(title: S1, msg: S2) -> InSigError {
        InSigError::new(
            title.as_ref().to_string(),
            Some(msg.as_ref().to_string()),
            None,
            None,
        )
    }

    /// Convert a random error to an HTTP Error response
    pub fn with_err<S1: AsRef<str>, S2: AsRef<str>>(
        title: S1,
        msg: S2,
        error: WrappedError,
    ) -> InSigError {
        InSigError::new(
            title.as_ref().to_string(),
            Some(msg.as_ref().to_string()),
            Some(error),
            None,
        )
    }

    // Helper function that creates a closure to pass to any .or_else function
    pub fn or_else<AnyString1: AsRef<str>, AnyString2: AsRef<str>>(
        title: AnyString1,
        msg: AnyString2,
    ) -> impl FnOnce(WrappedError) -> Result<(), InSigError> {
        move |err| {
            Err(InSigError::new(
                title.as_ref().to_string(),
                Some(msg.as_ref().to_string()),
                Some(err),
                None,
            ))
        }
    }

    // Builder notation functions:

    /// Start by setting the title only (minimum) and return object
    pub fn build<S: AsRef<str>>(title: S) -> InSigError {
        InSigError::new(title.as_ref().to_string(), None, None, None)
    }

    pub fn msg<S: AsRef<str>>(mut self, message: S) -> InSigError {
        self.msg = Some(message.as_ref().to_string());
        self
    }

    pub fn code(mut self, status_code: StatusCode) -> InSigError {
        self.code = status_code;
        self
    }

    pub fn error_obj(mut self, error: WrappedError) -> InSigError {
        self.inner_err = Some(format!("{:#?}", error));
        // self.inner_err = Some(error.to_string());
        self
    }

    pub fn error_obj_as_str<S: AsRef<str>>(mut self, error: S) -> InSigError {
        self.inner_err = Some(error.as_ref().to_string());
        self
    }

    // Returns a closure to map a DbErr easily
    pub fn map_db_err<S: AsRef<str>>(
        title: S,
        message: Option<S>,
    ) -> impl Fn(sqlx::Error) -> InSigError {
        move |err: sqlx::Error| {
            let new_error = InSigError::build(title.as_ref());
            let mut new_error = new_error.error_obj(err.into());

            // Add the optional message
            if let Some(inner_message) = &message {
                new_error = new_error.msg(inner_message);
            }

            new_error
        }
    }

    pub fn print_tracing(&self) {
        tracing::error!("A new error has been created with the following details: ");
        tracing::error!("Time: {}", self.time);
        tracing::error!("Code: {}", self.code);
        tracing::error!("Title: {}", self.title);
        tracing::error!("Message: {:?}", self.msg);
        tracing::error!("Inner Error: {:?}", self.inner_err);
        tracing::error!("Stack trace: ");
        for trace_line in self.call_stack.iter() {
            tracing::error!("{trace_line}");
        }
    }

    // Convert anything that implements Display into an http response error
    // pub fn from_display(error: impl std::fmt::Display) -> InSigError {
    //     InSigError::new(error.to_string(), StatusCode::INTERNAL_SERVER_ERROR)
    // }
}

// Makes it possible to return a Boxed InSigError as a responder
// impl ResponseError for Box<InSigError> {
//     fn status_code(&self) -> StatusCode {
//         self.code
//     }

//     fn error_response(&self) -> HttpResponse<actix_web::body::BoxBody> {
//         self.print_tracing();
//         HttpResponse::build(self.status_code())
//             .insert_header(ContentType::json())
//             .json(self)
//     }
// }

// Makes it possible to return an InSigError as a responder
impl ResponseError for InSigError {
    fn status_code(&self) -> StatusCode {
        self.code
    }

    fn error_response(&self) -> HttpResponse<actix_web::body::BoxBody> {
        self.print_tracing();
        HttpResponse::build(self.status_code())
            .insert_header(ContentType::json())
            .json(self)
    }
}

impl fmt::Display for InSigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "(I didn't know where this is used, so I added this message... sorry) {}",
            self.title
        )
    }
}

impl fmt::Debug for InSigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("InSigError")
            .field("time", &self.time)
            .field("title", &self.title)
            .field("msg", &self.msg)
            .field("inner_err", &self.inner_err)
            .field("call_stack", &"<trimmed call stack>")
            .field("code", &self.code)
            .finish()
    }
}
