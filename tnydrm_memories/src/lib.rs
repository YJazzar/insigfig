use actix_web::web;
use tnydrm_lib::router::ApplicationRouter;

pub struct AppRouter();
impl ApplicationRouter for AppRouter {
    fn configure(_configurator: &mut web::ServiceConfig) {}
}
