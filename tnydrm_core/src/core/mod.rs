use actix_web::dev::Server;
use actix_web::web::Data;
use actix_web::{App, HttpServer};
use diesel::r2d2::{ConnectionManager, Pool};
use diesel::PgConnection;
use tnydrm_lib::router::ApplicationRouter;
use std::net::TcpListener;
use tracing_actix_web::TracingLogger;

use tnydrm_lib::authentication::{authenticator_factory::AuthenticatorFactory, key_fetcher};

use self::routes::{get_user, health_check};

pub type DbPoolConnections = Pool<ConnectionManager<PgConnection>>;

pub mod application;
pub mod database_helpers;
mod routes;

pub struct ApplicationBaseUrl(pub String);

async fn create_server(
    listener: TcpListener,
    db_pool: DbPoolConnections,
    base_url: String,
) -> Result<Server, anyhow::Error> {
    let db_pool = Data::new(db_pool);
    let base_url = Data::new(ApplicationBaseUrl(base_url));

    // Create the fetcher and load the keys for the first time
    // Okay to panic on the first initialization to let us know early on server startup that something is wrong
    let jwk_key_result = key_fetcher::fetch_keys_or_panic_on_err().await;
    let authenticator = AuthenticatorFactory::new(&jwk_key_result);

    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            // set up DB pool to be used with web::Data<Pool> extractor
            .app_data(db_pool.clone())
            .app_data(base_url.clone())
            // Setup middleware layers
            .wrap(TracingLogger::default())
            .wrap(authenticator)
            // .wrap(middleware::Logger::default())

            // Register top level applications
            .configure(tnymem::app_router::AppRouter::configure)

            // Setup all the services
            .service(health_check)
            .service(get_user) // todo: remove when you know what you're doing
    })
    .listen(listener)?
    .run();

    Ok(server)
}
