mod header_parser;
mod verifier;
mod config;
mod authenticator_middleware;
mod periodic_task_handler;

pub mod key_fetcher;
pub mod authenticator_factory;

#[derive(Debug)]
pub enum AuthenticationError {
    InvalidKey,
    NoKidFound,
    InvalidAlgorithmUsed,
    FailedRsaDecode,
    FailedAuthentication,
    FailedHeaderDecode,
}