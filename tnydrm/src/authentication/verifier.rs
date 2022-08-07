// pub mod jwk;
use jsonwebtoken::{decode_header, decode, Algorithm, DecodingKey, Validation};
use serde::Deserialize;
use std::sync::{Arc, Mutex};
use tokio::task::JoinHandle;

use crate::authentication::key_manager::KeyManager;
use crate::authentication::AuthenticationError;

const ISSUER_URL: &'static str = "https://securetoken.google.com/";
const DEFAULT_PUBLIC_KEY_URL: &'static str =
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

#[derive(Debug, Deserialize)]
pub struct Claims {
    pub aud: String,    // The audience the token was issued for
    pub exp: i64,       // The expiry date -- as epoch seconds
    pub iss: String,    // The token issuer
    pub sub: String,    // The subject the token refers to
    pub iat: i64,       // Issued at -- as epoch seconds
}

fn get_token_from_header(header: &str) -> Option<String> {
    let prefix_len = "Bearer ".len();

    match header.len() {
        l if l < prefix_len => None,
        _ => Some(header[prefix_len..].to_string()),
    }
}

pub async fn verify(key_manager: &KeyManager, token: &String) -> Result<(), AuthenticationError> {
 
    // String the "Bearer " prefix from the JWT 
    let token = get_token_from_header(token).unwrap_or("".to_owned());

    // Get the token header (which should contain the kid and the alogrithm used)
    let token_header = decode_header(&token).or(Err(AuthenticationError::NoKidFound))?;
    tracing::trace!("toke_header: {:#?}", token_header);
 
    let kid = token_header.kid.ok_or(AuthenticationError::NoKidFound)?;
    tracing::info!("kid: {:#?}", kid);
 
    let (n, e) = key_manager.get_key_in_use(kid).await?;
    tracing::info!("n: {:#?}", n);
    tracing::info!("e: {:#?}", e);

    if token_header.alg != Algorithm::RS256 {
        return Err(AuthenticationError::InvalidAlgorithmUsed);
    } 

    let decode_key = match DecodingKey::from_rsa_components(n.as_str(), e.as_str()) {
        Ok(res) => res, 
        Err(_) => {
            return Err(AuthenticationError::FailedRsaDecode)
        }
    };

    let validation = Validation::new(Algorithm::RS256);
    let token_data = match decode::<Claims>(&token, &decode_key, &validation) {
        Ok(c) => c,
        Err(err) =>  {
            tracing::error!("Invalid login attempt detected with token: {:#?}",token);
            tracing::error!("Error thrown: {:#?}",err);
            return Err(AuthenticationError::FailedAuthentication);
        },
    };

    //todo: check the audience, issuer, ext

    println!("token data: {:#?}", token_data);
    return Ok(());
}


struct Verifier {
    verifier: Arc<Mutex<KeyManager>>,
    fetcher: Arc<KeyManager>,
    task_handler: Arc<Mutex<Box<JoinHandle<()>>>>,
}
impl Verifier {
    pub async fn new(project_id: String) -> JwkAuth {
        let public_key_url = DEFAULT_PUBLIC_KEY_URL.to_string();
        Self::_new(project_id, public_key_url).await
    }

    pub async fn _new(project_id: String, public_key_url: String) -> JwkAuth {
        let issuer = format!("{}{}", ISSUER_URL, project_id.clone());
        let audience = project_id;
        let fetcher = JwkFetcher::new(public_key_url);
        let jwk_key_result = fetcher.fetch_keys().await;
        let jwk_keys = match jwk_key_result {
            Ok(keys) => keys,
            Err(_) => {
                panic!("Unable to fetch jwk keys!")
            }
        };
        let mut instance = JwkAuth {
            verifier: Arc::new(Mutex::new(JwkVerifier::new(
                jwk_keys.keys,
                audience,
                issuer,
            ))),
            fetcher: Arc::new(fetcher),
            task_handler: Arc::new(Mutex::new(Box::new(tokio::spawn(async {})))),
        };
        instance.start_periodic_key_update();
        instance
    }
}