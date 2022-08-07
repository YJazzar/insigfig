use std::time::Duration;
use std::sync::Mutex;

use serde::Deserialize;
use crate::authentication::AuthenticationError;

const FALLBACK_TIMEOUT: Duration = Duration::from_secs(60);

#[derive(Debug)]
pub struct JwkConfiguration {
    pub jwk_url: String,
    pub audience: String,
    pub issuer: String,
}
impl JwkConfiguration {
    pub fn get() -> JwkConfiguration {
        JwkConfiguration {
            // jwk_url: "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com".to_owned(),
            jwk_url: "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com".to_owned(),
            audience: "botanicadas".to_owned(),
            issuer: "https://securetoken.google.com/botanicadash".to_owned(),
        }
    }
}

#[derive(Debug, Deserialize, Eq, PartialEq)]
struct JwkKey {
    pub e: String,
    pub alg: String,
    pub kty: String,
    pub kid: String,
    pub n: String,
}

#[derive(Debug, Deserialize)]
struct JwkKeyResponse {
    keys: Vec<JwkKey>,
}

pub struct KeyManager {
    jwk_config: JwkConfiguration,
    keys: Mutex<Vec<JwkKey>>,
    valid_until: Option<Duration>,
}
impl KeyManager {
    pub fn new() -> KeyManager {
        return KeyManager {
            jwk_config: JwkConfiguration::get(),
            keys: Mutex::new(vec![]),
            valid_until: None,
        };
    }

    /// Given a key (from a JWT's kid), returns the n and e values that we expect to be used for authentication
    pub async fn get_key_in_use(&self, key: String) -> Result<(String, String), AuthenticationError> {
        self.refresh_keys().await.unwrap(); //or(Err(AuthenticationError::FailedToFetchRsaKeys))
        let jwk = (*self.keys).iter().find(|&x| x.kid == key).ok_or(AuthenticationError::InvalidKey)?;
        return Ok((jwk.n.clone(), jwk.e.clone()));
    }

    async fn refresh_keys(&self) -> Result<(), anyhow::Error> {
        // Get the max age and key objects
        let http_response = reqwest::get(&self.jwk_config.jwk_url).await?;
        tracing::info!("http_response: {:#?}", &http_response);

        let max_age = self.get_max_age(&http_response).unwrap_or(FALLBACK_TIMEOUT);
        let result = http_response.json::<JwkKeyResponse>().await?;

        tracing::info!("max_age: {:#?}", max_age);
        tracing::info!("result: {:#?}", result);

        // Store them
        // self.valid_until = Some(max_age);
        *self.keys.lock().unwrap() = result.keys;

        // Indicate that the operation was successful
        return Ok(());
    }

    // Determine valid_until for the set of keys being read in
    fn get_max_age(&self, response: &reqwest::Response) -> Result<Duration, MaxAgeParseError> {
        let headers = response.headers();
        let header = headers.get("Cache-Control");

        let header_value = header.ok_or(MaxAgeParseError::NoCacheControlHeader)?;
        let header_cache_control = header_value.to_str().or(Err(MaxAgeParseError::NoCacheControlHeader))?;

        let tokens: Vec<&str> = header_cache_control.split(",").collect();
            for token in tokens {
                let key_value: Vec<&str> = token.split("=").map(|s| s.trim()).collect();
                let key = key_value.first().unwrap();
                let val = key_value.get(1);

                if String::from("max-age").eq(&key.to_lowercase()) {
                    match val {
                        Some(value) => {
                            return Ok(Duration::from_secs(
                                value
                                    .parse()
                                    .map_err(|_| MaxAgeParseError::NonNumericMaxAge)?,
                            ))
                        }
                        None => return Err(MaxAgeParseError::MaxAgeValueEmpty),
                    }
                }
            }
        return Err(MaxAgeParseError::NoMaxAgeSpecified);
     
    }

   

}

pub enum MaxAgeParseError {
    NoMaxAgeSpecified,
    NoCacheControlHeader,
    MaxAgeValueEmpty,
    NonNumericMaxAge,
}
