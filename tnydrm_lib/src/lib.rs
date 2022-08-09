#[macro_use]
extern crate lazy_static;
#[macro_use]
extern crate diesel;
#[macro_use]
extern crate diesel_migrations;

#[cfg(test)]
mod tests {}

pub mod authentication;
pub mod configuration;
pub mod logging;
pub mod router;
pub mod schema;
pub mod tracing;
pub mod registration;
pub mod database_setup;