use actix_web::{web};

mod base;

/// The function definition for that all routers providers(idk what I'm saying) must use.
pub type FunctionRouter = fn(&mut web::ServiceConfig);

// Plug all of our top level routers here.
pub fn get_all_routes() -> Vec<FunctionRouter> {
    vec![
        base::base_router
    ]
}

