#[macro_use]
extern crate diesel;
#[macro_use]
extern crate diesel_migrations;

use std::net::TcpListener;

use actix_web::{App, Error, get, post, HttpResponse, HttpServer, middleware, Responder, web};
use actix_web::dev::Server;
use actix_web::middleware::Logger;
use diesel::pg::PgConnection;
use diesel::prelude::*;
use diesel::r2d2::{self, ConnectionManager, Pool};
use diesel_migrations::embed_migrations;
use env_logger::Env;
use tracing::Instrument;
use tracing::subscriber::set_global_default;
use tracing_actix_web::TracingLogger;
use tracing_bunyan_formatter::{BunyanFormattingLayer, JsonStorageLayer};
use tracing_log::LogTracer;
use tracing_subscriber::{EnvFilter, layer::SubscriberExt, Registry};
use uuid::Uuid;
use tnydrm::actions;
use tnydrm::configuration::get_configuration;
use tnydrm::core::{DbPool, run};

use tnydrm_lib::*;


// mod actions;
// mod models;
// mod configuration;
// mod schema;
// mod core;


embed_migrations!();


#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_settings = get_configuration().expect("Could not parse the configuration information");

    env_logger::from_env(Env::default().default_filter_or("info")).init();

    // // Redirect all `log`'s events to our subscriber
    // LogTracer::init().expect("Failed to set logger");
    //
    //
    // // We are falling back to printing all spans at info-level or above
    // // if the RUST_LOG environment variable has not been set.
    // let env_filter = EnvFilter::try_from_default_env()
    //     .unwrap_or_else(|_| EnvFilter::new("info"));
    // let formatting_layer = BunyanFormattingLayer::new(
    //     "tnydrm".into(),
    //     // Output the formatted spans to stdout.
    //     std::io::stdout,
    // );
    // // The `with` method is provided by `SubscriberExt`, an extension
    // // trait for `Subscriber` exposed by `tracing_subscriber`
    // let subscriber = Registry::default()
    //     .with(env_filter)
    //     .with(JsonStorageLayer)
    //     .with(formatting_layer);
    // // `set_global_default` can be used by applications to specify
    // // what subscriber should be used to process spans.
    // set_global_default(subscriber).expect("Failed to set subscriber");

    tracing::info!("Configuration read in: {:#?}", config_settings);
    tracing::info!("Database URL: {:#?}", config_settings.database.connection_string());
    let manager = ConnectionManager::<PgConnection>::new(config_settings.database.connection_string());

    // https://github.com/diesel-rs/diesel/discussions/2947 to track why max_size is small
    let pool = r2d2::Pool::builder()
        .max_size(1)
        .build(manager)
        .expect("Failed to create pool.");

    tracing::info!("Created database connection pool");
    {
        tracing::info!("Running database migrations");
        embedded_migrations::run_with_output(&pool.get().unwrap(), &mut std::io::stdout());
    }

    tracing::info!("starting HTTP tests-server-impl at http://localhost:{}", config_settings.application_port);

    let address = format!("127.0.0.1:{}", config_settings.application_port);
    let listener = TcpListener::bind(address)?;

    run(listener, pool)?.await
}
