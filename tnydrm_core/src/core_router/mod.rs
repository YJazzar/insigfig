use actix_web::{get, web, HttpResponse, Responder};
use tnydrm_lib::{authorization::AuthorizationRouter, router::ApplicationRouter};
// use tnydrm_lib::authentication::{AuthClaims, AuthHeader};

pub struct CoreRouter();
impl ApplicationRouter for CoreRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(health_check);
        configurator.configure(AuthorizationRouter::configure);
    }
}

#[get("/health_check")]
pub async fn health_check() -> impl Responder {
    HttpResponse::Ok()
}
