use actix_web::{get, web, Error, HttpResponse, Responder};
use tnydrm_lib::{authorization::AuthorizationRouter, errors::TnyError, router::ApplicationRouter};
// use tnydrm_lib::authentication::{AuthClaims, AuthHeader};

pub struct CoreRouter();
impl ApplicationRouter for CoreRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(health_check);
        configurator.configure(AuthorizationRouter::configure);
    }
}

#[get("/health_check")]
pub async fn health_check() -> Result<HttpResponse, Error> {
    Err(TnyError::from_msg(format!("No user found with uid: jhgj")))?
    // HttpResponse::Ok()
}
