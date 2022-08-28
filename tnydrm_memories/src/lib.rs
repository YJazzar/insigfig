use actix_web::{post, web, Error, HttpResponse};
use tnydrm_lib::router::ApplicationRouter;

pub struct AppRouter();
impl ApplicationRouter for AppRouter {
    fn configure(configurator: &mut web::ServiceConfig) {}
}
