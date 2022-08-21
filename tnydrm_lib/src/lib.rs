#[macro_use]
extern crate lazy_static;
#[macro_use]
extern crate diesel;
#[macro_use]
extern crate diesel_migrations;

#[cfg(test)]
mod tests {}

pub mod authentication;
pub mod authorization;
pub mod configuration;
pub mod database_setup;
pub mod errors;
pub mod logging;
pub mod registration;
pub mod router;
pub mod schema;
pub mod tracing;
