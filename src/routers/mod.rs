use actix_web::web;

pub mod sync_hub;
mod base;
mod photos;
mod user;

/// The function definition for that functions that register routers must use.
pub type FunctionRouter = fn(&mut web::ServiceConfig);

// Plug all of our top level routers here.
pub fn get_all_routes() -> Vec<FunctionRouter> {
    vec![
        base::base_router,
        user::user_router,
        photos::photos_router,
        sync_hub::sync_hub_router,
    ]
}
