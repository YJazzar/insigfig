use actix_web::{
    get,
    web::{self},
    Error, HttpResponse,
};

use sea_orm::prelude::*;

pub fn base_router(configurator: &mut web::ServiceConfig) {
    configurator.service(health_check);
}

#[get("/health_check")]
async fn health_check() -> Result<HttpResponse, Error> {
    Ok(HttpResponse::Ok().finish())
}
