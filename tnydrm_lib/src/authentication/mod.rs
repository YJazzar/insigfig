use serde::{Serialize, Deserialize};
use actix_web::web;

mod header_parser;
mod verifier;
mod config;
mod authenticator_middleware;
mod periodic_task_handler;

pub mod key_fetcher;
pub mod authenticator_factory;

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

pub type AuthClaims = Option<web::ReqData<Result<Claims,AuthenticationError>>>;
pub type AuthHeader = Option<web::ReqData<Result<jsonwebtoken::Header,AuthenticationError>>>;