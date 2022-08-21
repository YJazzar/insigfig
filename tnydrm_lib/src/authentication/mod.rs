use std::fmt;

use actix_web::{http::Error, web, HttpResponse, ResponseError};
use serde::{Deserialize, Serialize};

use crate::errors::TnyError;

mod authenticator_middleware;
mod config;
mod header_parser;
mod periodic_task_handler;
mod verifier;

pub mod authenticator_factory;
pub mod key_fetcher;

#[derive(Debug, Copy, Clone)]
pub enum AuthenticationError {
    InvalidKey,
    NoKidFound,
    InvalidAlgorithmUsed,
    FailedRsaDecode,
    FailedAuthentication,
    FailedHeaderDecode,
}

#[derive(Debug, Serialize, Deserialize, PartialEq, Clone)]
pub struct Claims {
    pub aud: String,
    pub exp: i64,
    pub iss: String,
    pub sub: String, // Used as the UID of the user
    pub iat: i64,
}

pub type AuthClaims = Option<web::ReqData<Result<Claims, AuthenticationError>>>;
pub type AuthHeader = Option<web::ReqData<Result<jsonwebtoken::Header, AuthenticationError>>>;

/// Given a user's claim, returns an the UID string, or returns an error
pub fn get_uid(user: AuthClaims) -> Result<String, AuthenticationError> {
    match user {
        None => Err(AuthenticationError::FailedAuthentication),
        Some(auth_result) => match auth_result.into_inner() {
            Ok(user_claims) => Ok(user_claims.sub),
            Err(error) => Err(error),
        },
    }
}

/// Given a user's claim, returns an the UID string, or returns an HTTP response error
/// example:
/// ```
/// let uid = get_uid_or_err(user)?;
/// let copy_uid = new_user.uid.clone();
///
/// if uid != copy_uid {
///     Err(TnyError::from_msg(format!(
///         "Something went wrong... The UID received from the JWT ({}), was different from the one passed in the http body ({})",
///         uid, copy_uid
///     )))?;
/// }
/// ```
pub fn get_uid_or_err(user: AuthClaims) -> Result<String, TnyError> {
    let uid = get_uid(user).map_err(TnyError::from_display)?;
    Ok(uid)
}

impl fmt::Display for AuthenticationError {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            AuthenticationError::InvalidKey => write!(f, "AuthenticationError::InvalidKey"),
            AuthenticationError::NoKidFound => write!(f, "AuthenticationError::NoKidFound"),
            AuthenticationError::InvalidAlgorithmUsed => write!(f, "AuthenticationError::InvalidAlgorithmUsed"),
            AuthenticationError::FailedRsaDecode => write!(f, "AuthenticationError::FailedRsaDecode"),
            AuthenticationError::FailedAuthentication => write!(f, "AuthenticationError::FailedAuthentication"),
            AuthenticationError::FailedHeaderDecode => write!(f, "AuthenticationError::FailedHeaderDecode"),
        }
    }
}
