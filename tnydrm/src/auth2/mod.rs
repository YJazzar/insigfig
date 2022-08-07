mod header_parser;
mod verifier;
mod config;
mod authenticator_middleware;

pub mod key_fetcher;
pub mod authenticator_factory;

#[derive(Debug)]
pub enum AuthenticationError {
    InvalidKey,
    NoKidFound,
    InvalidAlgorithmUsed,
    FailedRsaDecode,
    FailedAuthentication,
    FailedToFetchRsaKeys,
    FailedHeaderDecode,
    InvalidSignature,
}