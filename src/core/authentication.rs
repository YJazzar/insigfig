use actix_web::HttpRequest;
use reqwest::header;

const KRATOS_COOKIE: &'static str = "ory_kratos_session";

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmI {
    pub body: String,
}

pub async fn get_user(req: HttpRequest) -> Option<WhoAmI> {
    let client = reqwest::Client::new();

    // Get the cookie as a string
    let cookie = req.cookie(KRATOS_COOKIE);
    if cookie.is_none() {
        return None;
    }
    let cookie = cookie.expect("Could not extract user cookie");
    let cookie = format!("{:}={:}", KRATOS_COOKIE, cookie.value());

    tracing::error!("Cookie found nom nom: {:}", cookie);

    // Construct the cookie header struct
    let cookie_header = header::HeaderValue::from_str(&cookie);
    if let Err(_e) = cookie_header {
        return None;
    }
    let cookie_header = cookie_header.unwrap();

    let mut request_headers = header::HeaderMap::new();
    request_headers.insert(header::COOKIE, cookie_header);
    // let client = reqwest::blocking::ClientBuilder::new()
    //     .default_headers(request_headers)
    //     .cookie_store(true)
    //     .build()
    //     .unwrap();

    let response = client
        // Use the returned application address
        .get(&format!("http://localhost:4433/sessions/whoami"))
        .headers(request_headers)
        .send()
        .await
        .expect("Failed to execute request.");

    let body = match response.text().await {
        Ok(contents) => contents,
        _ => return None,
    };

    Some(WhoAmI { body })
}
