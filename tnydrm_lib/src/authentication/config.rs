use std::time::Duration;

#[derive(Debug, PartialEq)]
pub struct JwkConfiguration {
    pub jwk_url: &'static str,
    pub audience: &'static str,
    pub issuer: &'static str,
    pub fallback_timeout: Duration,
}

pub const JWK_CONFIGURATION: JwkConfiguration = JwkConfiguration {
    jwk_url: "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
    audience: "botanicadash", //todo: hahahahaha i gotchu good
    issuer: "https://securetoken.google.com/botanicadash",
    fallback_timeout: Duration::from_secs(6),
};

