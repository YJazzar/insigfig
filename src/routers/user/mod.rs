use actix_web::{
    get, post,
    web::{self, Bytes},
    Error, HttpRequest, HttpResponse,
};

use crate::core::authentication;

pub fn user_router(configurator: &mut web::ServiceConfig) {
    configurator.service(whoami_test);
    configurator.service(after_registration);
}

#[get("/user/whoami_test")]
async fn whoami_test(req: HttpRequest) -> Result<HttpResponse, Error> {
    let user = authentication::get_user(req).await;

    if let Some(body) = user {
        let hmm = serde_json::to_value(&body);
        if let Ok(val) = hmm {
            return Ok(HttpResponse::Ok().body(val.to_string()));
        }
    }

    Ok(HttpResponse::Ok().body("{'result': 'no user found'}"))
}

#[post("/user/after_registration")]
async fn after_registration(bytes: Bytes) -> Result<HttpResponse, Error> {
    tracing::error!("after registration hook was called");

    match String::from_utf8(bytes.to_vec()) {
        Ok(text) => tracing::error!("Body: {:#}", text),
        Err(_) => tracing::error!("Could not parse the body? (missing body maybe?"),
    }

    Ok(HttpResponse::Ok().body("{'result': 'no user found'}"))
}
