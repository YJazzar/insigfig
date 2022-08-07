use crate::auth2::header_parser::get_max_age;
use reqwest;
use serde::{Deserialize, Serialize};
use std::time::Duration;

use super::config::JWK_CONFIGURATION;

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct KeyResponse {
    pub keys: Vec<Jwk>,
}

#[derive(Debug, Serialize, Deserialize, Eq, PartialEq, Clone)]
pub struct Jwk {
    pub e: String,
    pub alg: String,
    pub kty: String,
    pub kid: String,
    pub n: String,
    pub r#use: String,
}

#[derive(Debug, PartialEq, Clone)]
pub struct Jwks {
    pub keys: Vec<Jwk>,
    pub validity: Duration,
}

#[derive(Debug)]
pub enum KeyFetchError {
    RequestError(reqwest::Error),
    ResponseBodyError(reqwest::Error),
}

pub async fn fetch_keys() -> Result<Jwks, KeyFetchError> {
    // Request the google page that contains our precious key secrets
    let response = reqwest::get(JWK_CONFIGURATION.jwk_url)
        .await
        .map_err(|e| KeyFetchError::RequestError(e))?;

    // Get the max age
    let max_age = get_max_age(&response).unwrap_or(JWK_CONFIGURATION.fallback_timeout);

    let response_body = response
        .json::<KeyResponse>()
        .await
        .map_err(|e| KeyFetchError::ResponseBodyError(e))?;
    return Ok(Jwks {
        keys: response_body.keys,
        validity: max_age,
    });
}

pub async fn fetch_keys_or_panic_on_err() -> Jwks {
    match fetch_keys().await {
        Ok(jwks) => return jwks,
        Err(error) => panic!(
            "Unable to fetch jwk keys! Address used: {}. Error outputted: {:#?}",
            JWK_CONFIGURATION.jwk_url, error
        ),
    };
}

// #[cfg(test)]
// mod tests {
//     use super::*;
//     use crate::tests::*;

//     #[tokio::test]
//     async fn test_new_with_url() {
//         let url = "http://example/test".to_string();
//         let result = JwkFetcher::new(url.clone());
//         assert_eq!(result.url, url);
//     }

//     #[tokio::test]
//     async fn test_fetch_keys() {
//         let mock_server = get_mock_server().await;
//         let keys = get_test_keys();
//         let result = JwkFetcher::new(get_mock_url(&mock_server))
//             .fetch_keys()
//             .await;
//         assert!(result.is_ok());
//         assert_eq!(
//             result.unwrap(),
//             Jwks {
//                 keys: keys,
//                 validity: Duration::from_secs(20045)
//             }
//         );
//     }

//     #[tokio::test]
//     async fn test_fetch_keys_request_error() {
//         let result = JwkFetcher::new("http://example/test".to_string())
//             .fetch_keys()
//             .await;
//         assert!(result.is_err());
//     }

//     #[tokio::test]
//     async fn test_fetch_keys_invalid_response() {
//         let mock_server = get_mock_server_invalid_response().await;
//         let result = JwkFetcher::new(get_mock_url(&mock_server))
//             .fetch_keys()
//             .await;
//         assert!(result.is_err());
//     }
// }
