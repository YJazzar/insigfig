use actix_cors::Cors;
use actix_session::storage::RedisSessionStore;
use actix_session::SessionMiddleware;
use actix_web::cookie::Key;
use actix_web::dev::Server;
use actix_web::web::Data;
use actix_web::{http, App, HttpServer};
use aws_sdk_s3::Client;

use std::net::TcpListener;
use tnydrm_lib::database_setup::DbPoolConnections;
use tnydrm_lib::router::ApplicationRouter;
use tracing_actix_web::TracingLogger;

pub struct ApplicationBaseUrl(pub String);

pub async fn create_server(
    listener: TcpListener,
    db_pool: DbPoolConnections,
    base_url: String,
    s3_client: Client,
    redis_url: String,
) -> Result<Server, anyhow::Error> {
    let db_pool = Data::new(db_pool);
    let base_url = Data::new(ApplicationBaseUrl(base_url));
    let s3_client = Data::new(s3_client);
    let redis_store = RedisSessionStore::new(redis_url).await?;

    // TODO: extract this to config
    let secret_key =
        Key::from("this is a big secret  super-long-and-secret-random-key-needed-to-verify-message-integrity".as_bytes());
    // let message_store = CookieMessageStore::builder(secret_key.clone()).build();

    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            //
            // set up DB pool to be used with web::Data<Pool> extractor
            .app_data(db_pool.clone())
            .app_data(base_url.clone())
            .app_data(s3_client.clone())
            //
            // Setup middleware layers
            .wrap(TracingLogger::default())
            .wrap(SessionMiddleware::new(redis_store.clone(), secret_key.clone()))
            .wrap(get_cors_middleware())
            // .wrap(middleware::Logger::default())
            //
            // Register top level applications
            .configure(crate::core_router::CoreRouter::configure)
            .configure(tnydrm_lib::security::registration::UserRegistrationRouter::configure)
            .configure(tnydrm_memories::AppRouter::configure)
    })
    .listen(listener)?
    .run();

    Ok(server)
}

pub fn get_cors_middleware() -> Cors {
    Cors::default()
        .allowed_origin("http://localhost:3000")
        .allowed_methods(vec!["GET", "POST"])
        .allowed_headers(vec![http::header::AUTHORIZATION, http::header::ACCEPT])
        .allowed_header(http::header::CONTENT_TYPE)
        .max_age(3600)
}
