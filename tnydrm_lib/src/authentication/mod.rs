use actix_web::web;
use serde::{Deserialize, Serialize};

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
    pub sub: String,
    pub iat: i64,
}

pub type AuthClaims = Option<web::ReqData<Result<Claims, AuthenticationError>>>;
pub type AuthHeader = Option<web::ReqData<Result<jsonwebtoken::Header, AuthenticationError>>>;
