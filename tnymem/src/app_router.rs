
use tnydrm_lib::router::ApplicationRouter;
use actix_web::{get, web, HttpResponse, Responder};

pub struct AppRouter(); 
impl ApplicationRouter for AppRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(custom);
    }
}

#[get("/custom")]
pub async fn custom() -> impl Responder {
    HttpResponse::Ok().body("this is from a custom endpoint")
}