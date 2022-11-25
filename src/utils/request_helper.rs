use reqwest::{
    header::{self, HeaderMap},
    Body, Client, Error, Response,
};

lazy_static::lazy_static! {
    static ref REQ_CLIENT: Client = reqwest::Client::builder().build().unwrap();
    // static ref REQ_CLIENT: Client = reqwest::Client::new();
}

pub struct RequestHelper;
impl RequestHelper {
    pub async fn make_post_request<T: Into<Body>>(url: String, body: T) -> Result<Response, Error> {
        let response = REQ_CLIENT
            .clone()
            .put(url)
            .header(header::CONTENT_TYPE, "application/json")
            .body(body)
            .send()
            .await;

        response
    }

    pub async fn make_get_request(
        url: String,
        headers: Option<HeaderMap>,
    ) -> Result<Response, Error> {
        let resolved_headers;
        if let Some(headers) = headers {
            resolved_headers = headers;
        } else {
            resolved_headers = HeaderMap::new();
        }

        let response = REQ_CLIENT
            .clone()
            .get(url)
            .headers(resolved_headers)
            .send()
            .await;

        response
    }
}
