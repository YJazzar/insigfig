use actix_web::web;



pub trait ApplicationRouter {
    fn configure(configurator: &mut web::ServiceConfig);
}