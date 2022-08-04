// pub mod jwk;
use jsonwebtoken::{decode_header, decode, Algorithm, DecodingKey, Header, Validation, errors::ErrorKind};
use serde::Deserialize;


#[derive(Debug, Deserialize)]
pub struct Claims {
    pub aud: String,    // The audience the token was issued for
    pub exp: i64,       // The expiry date -- as epoch seconds
    pub iss: String,    // The token issuer
    pub sub: String,    // The subject the token refers to
    pub iat: i64,       // Issued at -- as epoch seconds
}

fn fetch_keys() -> Vec::<String> {
    return vec!["063a7ca43c3c7603674eda4be97725b73d0dc01f".to_owned(), "1af60c17e2d6f8ad534c400c5a16d676fad777e6".to_owned()];
}

fn is_correct_key(key: String) -> bool {
    let keys = fetch_keys();
    return keys.contains(&key); 
} 

pub fn verify(token: &String) -> bool {

    let token_header: Header = match decode_header(token) {
        Ok(header) => header,
        _ => return false
    };

    println!("token header: {:#?}", token_header);

    match token_header.kid {
        Some(kid) => is_correct_key(kid), 
        None => return false
    };

    if token_header.alg != Algorithm::RS256 {
        return false;
    } 

    // let secret = b"MIIDHDCCAgSgAwIBAgIIcPL27Avho/UwDQYJKoZIhvcNAQEFBQAwMTEvMC0GA1UE\nAwwmc2VjdXJldG9rZW4uc3lzdGVtLmdzZXJ2aWNlYWNjb3VudC5jb20wHhcNMjIw\nNzIyMDkzODUyWhcNMjIwODA3MjE1MzUyWjAxMS8wLQYDVQQDDCZzZWN1cmV0b2tl\nbi5zeXN0ZW0uZ3NlcnZpY2VhY2NvdW50LmNvbTCCASIwDQYJKoZIhvcNAQEBBQAD\nggEPADCCAQoCggEBALTCwerRqaYnizaes+dFyrY8wfGajDCWgnuA4fF25blfCsco\nQF8wXo6WPdOLtyvm4sE0WPQeVZVlQUf1XU2NG60AEWKZ4JZ+tBQAYcFvelXyWCi4\n9RYFJd42ZNltqcKSG8A9/g5es+Eh31J7oMQiRaZKZUaX+o7ouy3V1zdqI6WrlJ6e\n0IDALDaSegqoAVyAsbO8wOINMZBFD1a20YZ7GMm2Jv7L6znJnDlBerBYdE4kqkyT\nhfCA3XZi5o7q7RPpKlKtJ1zMltLvYAyjTPezVRIR3mEOyCDFTAAh9AX4pGvw6HYB\nFvGbBWIHrg2zTcxqlCAbBdbFzvQyljtAIhAYPD8CAwEAAaM4MDYwDAYDVR0TAQH/\nBAIwADAOBgNVHQ8BAf8EBAMCB4AwFgYDVR0lAQH/BAwwCgYIKwYBBQUHAwIwDQYJ\nKoZIhvcNAQEFBQADggEBAARAM9TW+B99nmq9cKZtkkin/oc985vh6rz2Ur8OZcY0\nYCR8a6AyWBpNv7p9Hzq+Y3IbXgEnWeJuSC3qrCs9/Cg+Uctyfl/gjtor5TZrCzHK\nH/tAt/KJRP9icTV1+KF/CE9pHF1eVsucZltO/4pSb12SHqmVtq2/fMZJUR4JwIqt\n2of/Xvvs2Eu8TAOpBXMCEtk4nBpoXsZmbEaUj779+VSOPfuqyAGF6DGbAaBJp9QY\nDmnU+133eapztRt6df6AHPdVUEAdTZgaxpGnGSVPNXvl/e+HV7KdETHrEzRBrBCg\nNEAraaVQ4GbkIgjBJpwzJ0QgGeqDbIREXQX8HgOSiFw=";
    let decode_key = match DecodingKey::from_rsa_components(
        "tMLB6tGppieLNp6z50XKtjzB8ZqMMJaCe4Dh8XbluV8KxyhAXzBejpY904u3K-biwTRY9B5VlWVBR_VdTY0brQARYpngln60FABhwW96VfJYKLj1FgUl3jZk2W2pwpIbwD3-Dl6z4SHfUnugxCJFpkplRpf6jui7LdXXN2ojpauUnp7QgMAsNpJ6CqgBXICxs7zA4g0xkEUPVrbRhnsYybYm_svrOcmcOUF6sFh0TiSqTJOF8IDddmLmjurtE-kqUq0nXMyW0u9gDKNM97NVEhHeYQ7IIMVMACH0Bfika_DodgEW8ZsFYgeuDbNNzGqUIBsF1sXO9DKWO0AiEBg8Pw",
        "AQAB"
    ) {
        Ok(res) => res, 
        Err(err) => panic!("{:#?}",err)
    };

    let validation = Validation::new(Algorithm::RS256);
    let token_data = match decode::<Claims>(&token, &decode_key, &validation) {
        Ok(c) => c,
        
        Err(err) => match err.kind() {
            ErrorKind::ExpiredSignature => return false,
            _ => {println!("{:#?}", err); panic!("lol ofc")}
        },
    };


    println!("token data: {:#?}", token_data);
    return true;
}



#[derive(Debug)]
pub struct JwkConfiguration {
    pub jwk_url: String,
    pub audience: String,
    pub issuer: String,
}


pub fn get_configuration() -> JwkConfiguration {
    JwkConfiguration {
        jwk_url: "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com".to_owned(),
        audience: "botanicadash".to_owned(),
        issuer: "https://securetoken.google.com/botanicadash".to_owned(),
    }
}
