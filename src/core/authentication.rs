use actix_web::HttpRequest;



#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmI {
   pub body: String
}

pub async fn get_user(req: HttpRequest) -> WhoAmI {
    let client = reqwest::Client::new();

    // let cookie = req.cookie("ory_kratos_session");

    let response = client
        // Use the returned application address
        .get(&format!("http://localhost:4433/sessions/whoami"))
        // .headers(reqwes)
        .send()
        .await
        .expect("Failed to execute request.");

    let body = match response.text().await {
        Ok(contents) => contents, 
        _ => "Nothing found".to_owned()
    };

    WhoAmI {
        body
    }
}
