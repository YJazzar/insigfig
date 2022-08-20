use actix_cors::Cors;
use actix_web::dev::Server;
use actix_web::web::Data;
use actix_web::{http, App, HttpServer};
use aws_sdk_s3::Client;
use std::net::TcpListener;
use tnydrm_lib::database_setup::DbPoolConnections;
use tnydrm_lib::router::ApplicationRouter;
use tracing_actix_web::TracingLogger;

use tnydrm_lib::authentication::{authenticator_factory::AuthenticatorFactory, key_fetcher};

pub struct ApplicationBaseUrl(pub String);

pub async fn create_server(
    listener: TcpListener,
    db_pool: DbPoolConnections,
    base_url: String,
    // s3_client: Client,
) -> Result<Server, anyhow::Error> {
    let db_pool = Data::new(db_pool);
    let base_url = Data::new(ApplicationBaseUrl(base_url));
    // let s3_client = Data::new(s3_client);

    // Create the fetcher and load the keys for the first time
    // Okay to panic on the first initialization to let us know early on server startup that something is wrong
    let jwk_key_result = key_fetcher::fetch_keys_or_panic_on_err().await;
    let authenticator = AuthenticatorFactory::new(&jwk_key_result);

    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            //
            // set up DB pool to be used with web::Data<Pool> extractor
            .app_data(db_pool.clone())
            .app_data(base_url.clone())
            // .app_data(s3_client.clone())
            //
            // Setup middleware layers
            .wrap(TracingLogger::default())
            .wrap(authenticator)
            .wrap(get_cors_middleware())
            // .wrap(middleware::Logger::default())
            //
            // Register top level applications
            .configure(tnymem::AppRouter::configure)
            .configure(tnydrm_lib::registration::UserRegistrationRouter::configure)
            .configure(crate::core_router::CoreRouter::configure)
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
