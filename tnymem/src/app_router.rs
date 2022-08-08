use actix_web::{get, web, HttpResponse, Responder};
use tnydrm_lib::router::ApplicationRouter;

pub struct AppRouter();
impl ApplicationRouter for AppRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(custom);
    }
}

#[get("/custom")]
pub async fn custom() -> impl Responder {
    return HttpResponse::Ok().body("this is from a custom endpoint");
}
