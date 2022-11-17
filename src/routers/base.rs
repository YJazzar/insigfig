use actix_web::{web, HttpResponse, Error, get, HttpRequest};

use crate::core::authentication;


pub fn base_router(configurator: &mut web::ServiceConfig) {
    configurator.service(health_check);
    configurator.service(whoami_test);
}

#[get("/health_check")]
async fn health_check() -> Result<HttpResponse, Error> {
    Ok(HttpResponse::Ok().finish())
}

#[get("/whoami_test")]
async fn whoami_test(req: HttpRequest) -> Result<HttpResponse, Error> {
    let user = authentication::get_user(req).await;

    Ok(HttpResponse::Ok().body(user.body))
}

