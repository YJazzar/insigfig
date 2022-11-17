use actix_web::{web, HttpResponse, Error, get, HttpRequest};


pub fn base_router(configurator: &mut web::ServiceConfig) {
    configurator.service(health_check);
}

#[get("/health_check")]
async fn health_check() -> Result<HttpResponse, Error> {
    Ok(HttpResponse::Ok().finish())
}


