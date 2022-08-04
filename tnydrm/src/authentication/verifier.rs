
// pub mod jwk;
use jsonwebtoken::{decode_header, decode, Algorithm, DecodingKey, Validation};
use serde::Deserialize;

use crate::authentication::key_manager::KeyManager;
use crate::authentication::AuthenticationError;

#[derive(Debug, Deserialize)]
pub struct Claims {
    pub aud: String,    // The audience the token was issued for
    pub exp: i64,       // The expiry date -- as epoch seconds
    pub iss: String,    // The token issuer
    pub sub: String,    // The subject the token refers to
    pub iat: i64,       // Issued at -- as epoch seconds
}

pub fn verify(token: &String) -> Result<(), AuthenticationError> {

    tracing::info!("token: {:#?}", decode_header(token));

    let token_header = decode_header(token).or(Err(AuthenticationError::NoKidFound))?;
    let kid = token_header.kid.ok_or(AuthenticationError::NoKidFound)?;
    let (n, e) = KeyManager::new().get_key_in_use(kid)?;


    if token_header.alg != Algorithm::RS256 {
        return Err(AuthenticationError::InvalidAlgorithmUsed);
    } 

    // let secret = b"MIIDHDCCAgSgAwIBAgIIcPL27Avho/UwDQYJKoZIhvcNAQEFBQAwMTEvMC0GA1UE\nAwwmc2VjdXJldG9rZW4uc3lzdGVtLmdzZXJ2aWNlYWNjb3VudC5jb20wHhcNMjIw\nNzIyMDkzODUyWhcNMjIwODA3MjE1MzUyWjAxMS8wLQYDVQQDDCZzZWN1cmV0b2tl\nbi5zeXN0ZW0uZ3NlcnZpY2VhY2NvdW50LmNvbTCCASIwDQYJKoZIhvcNAQEBBQAD\nggEPADCCAQoCggEBALTCwerRqaYnizaes+dFyrY8wfGajDCWgnuA4fF25blfCsco\nQF8wXo6WPdOLtyvm4sE0WPQeVZVlQUf1XU2NG60AEWKZ4JZ+tBQAYcFvelXyWCi4\n9RYFJd42ZNltqcKSG8A9/g5es+Eh31J7oMQiRaZKZUaX+o7ouy3V1zdqI6WrlJ6e\n0IDALDaSegqoAVyAsbO8wOINMZBFD1a20YZ7GMm2Jv7L6znJnDlBerBYdE4kqkyT\nhfCA3XZi5o7q7RPpKlKtJ1zMltLvYAyjTPezVRIR3mEOyCDFTAAh9AX4pGvw6HYB\nFvGbBWIHrg2zTcxqlCAbBdbFzvQyljtAIhAYPD8CAwEAAaM4MDYwDAYDVR0TAQH/\nBAIwADAOBgNVHQ8BAf8EBAMCB4AwFgYDVR0lAQH/BAwwCgYIKwYBBQUHAwIwDQYJ\nKoZIhvcNAQEFBQADggEBAARAM9TW+B99nmq9cKZtkkin/oc985vh6rz2Ur8OZcY0\nYCR8a6AyWBpNv7p9Hzq+Y3IbXgEnWeJuSC3qrCs9/Cg+Uctyfl/gjtor5TZrCzHK\nH/tAt/KJRP9icTV1+KF/CE9pHF1eVsucZltO/4pSb12SHqmVtq2/fMZJUR4JwIqt\n2of/Xvvs2Eu8TAOpBXMCEtk4nBpoXsZmbEaUj779+VSOPfuqyAGF6DGbAaBJp9QY\nDmnU+133eapztRt6df6AHPdVUEAdTZgaxpGnGSVPNXvl/e+HV7KdETHrEzRBrBCg\nNEAraaVQ4GbkIgjBJpwzJ0QgGeqDbIREXQX8HgOSiFw=";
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

    println!("token data: {:#?}", token_data);
    return Ok(());
}


