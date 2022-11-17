use actix_web::{get, web, Error, HttpRequest, HttpResponse};

use crate::core::authentication;

pub fn user_router(configurator: &mut web::ServiceConfig) {
    configurator.service(whoami_test);
}

#[get("/user/whoami_test")]
async fn whoami_test(req: HttpRequest) -> Result<HttpResponse, Error> {
    let user = authentication::get_user(req).await;

    if let Some(body) = user {

        return Ok(HttpResponse::Ok().body(body.body));
    }
    
    Ok(HttpResponse::Ok().body("{'result': 'no user found'}"))
}
