use crate::auth2::config::JWK_CONFIGURATION;
use crate::auth2::key_fetcher::Jwk;
use crate::auth2::AuthenticationError;
use jsonwebtoken::decode_header;
use jsonwebtoken::TokenData;
use jsonwebtoken::{decode, Algorithm, DecodingKey, Validation};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::str::FromStr;

#[derive(Debug, Serialize, Deserialize, PartialEq)]
pub struct Claims {
    pub aud: String,
    pub exp: i64,
    pub iss: String,
    pub sub: String,
    pub iat: i64,
}

#[derive(Debug, PartialEq)]
pub struct Verifier {
    keys: HashMap<String, Jwk>,
}

impl Verifier {
    pub fn new(keys: &Vec<Jwk>) -> Verifier {
        Verifier {
            keys: Verifier::keys_to_map(keys),
        }
    }

    fn decode_token_with_key(
        &self,
        key: &Jwk,
        token: &String,
    ) -> Result<TokenData<Claims>, AuthenticationError> {
        // Check the algorithm used
        let algorithm = match Algorithm::from_str(&key.alg) {
            Ok(alg) => alg,
            Err(_error) => return Err(AuthenticationError::InvalidAlgorithmUsed),
        };

        // Construct the validation object that the JWT must conform to
        let mut validation = Validation::new(algorithm);
        validation.set_audience(&[JWK_CONFIGURATION.audience]);
        validation.set_issuer(&[JWK_CONFIGURATION.issuer.clone()]);

        // Get the decoding key using the juicy secret values n and e
        let key = match DecodingKey::from_rsa_components(&key.n, &key.e) {
            Ok(res) => res,
            Err(_) => return Err(AuthenticationError::FailedRsaDecode),
        };

        // Decode
        return decode::<Claims>(token, &key, &validation)
            .map_err(|error| {
                tracing::error!("Error while decoding token and getting claims: {:#?}", error);
                return AuthenticationError::InvalidSignature;
            });
    }

    pub fn verify(&self, token: &String) -> Result<TokenData<Claims>, AuthenticationError> {
        let token_kid = match decode_header(token).map(|header| header.kid) {
            Ok(Some(header)) => header,
            Ok(None) => {
                tracing::error!("decode_header returned no data");
                return Err(AuthenticationError::FailedHeaderDecode)
            },
            Err(error) => {
                tracing::error!("decode_header error: {:#?}", error);
                return Err(AuthenticationError::FailedHeaderDecode)
            },
        };

        let jwk_key = match self.get_key(&token_kid) {
            Some(key) => key,
            _ => return Err(AuthenticationError::InvalidKey),
        };

        match self.decode_token_with_key(jwk_key, token) {
            Ok(token_data) => Ok(token_data),
            error => return error,
        }
    }

    pub fn get_key(&self, key_id: &str) -> Option<&Jwk> {
        self.keys.get(key_id)
    }

    pub fn set_keys(&mut self, keys: Vec<Jwk>) {
        self.keys = Verifier::keys_to_map(&keys);
    }

    fn keys_to_map(keys: &Vec<Jwk>) -> HashMap<String, Jwk> {
        let mut keys_as_map = HashMap::new();
        for key in keys {
            keys_as_map.insert(key.kid.clone(), key.clone());
        }
        keys_as_map
    }
}

// #[cfg(test)]
// mod tests {
//     use super::*;
//     use crate::tests::*;

//     #[test]
//     fn test_keys_to_map() {
//         let keys = get_test_keys();
//         let map = keys_to_map(keys.clone());
//         let mut expected = HashMap::new();
//         expected.insert(keys[0].kid.clone(), keys[0].clone());
//         expected.insert(keys[1].kid.clone(), keys[1].clone());
//         assert_eq!(expected, map);
//     }

//     #[test]
//     fn test_jwk_verifier_new() {
//         let keys = get_test_keys();
//         let map = keys_to_map(keys.clone());
//         let expected = JwkVerifier {
//             keys: map,
//             config: JwkConfig {
//                 audience: "aud".to_string(),
//                 issuer: "iss".to_string(),
//             },
//         };
//         let obtained = JwkVerifier::new(keys, "aud".to_string(), "iss".to_string());
//         assert_eq!(expected, obtained);
//     }

//     #[test]
//     fn test_get_key() {
//         let keys = get_test_keys();
//         let verifier = JwkVerifier::new(keys.clone(), "aud".to_string(), "iss".to_string());
//         assert_eq!(verifier.get_key("kid-0"), Some(&keys[0]));
//         assert_eq!(verifier.get_key("kid-1"), Some(&keys[1]));
//     }

//     #[test]
//     fn test_get_config() {
//         let keys = get_test_keys();
//         let verifier = JwkVerifier::new(keys.clone(), "aud".to_string(), "iss".to_string());
//         assert_eq!(
//             verifier.get_config(),
//             Some(&JwkConfig {
//                 audience: "aud".to_string(),
//                 issuer: "iss".to_string(),
//             })
//         );
//     }

//     #[test]
//     fn test_set_keys() {
//         let keys = get_test_keys();
//         let mut verifier = JwkVerifier::new(keys.clone(), "aud".to_string(), "iss".to_string());
//         verifier.set_keys(vec![]);
//         assert!(verifier.get_key("kid-0").is_none());
//     }
// }
