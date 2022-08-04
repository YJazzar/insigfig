use actix_web::dev::Server;
use actix_web::web::Data;
use actix_web::{App, HttpServer};
use diesel::r2d2::{ConnectionManager, Pool};
use diesel::PgConnection;
use std::net::TcpListener;
use tracing_actix_web::TracingLogger;

use crate::authentication::AuthenticatorMiddleware;
use crate::authentication::Authenticator;

use self::routes::{echo, get_user, health_check};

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

    // let custom_middleware = TracingLogger::<DomainRootSpanBuilder>::new();

    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            .wrap(TracingLogger::default())
            .wrap(Authenticator{})
            // .wrap(middleware::Logger::default())
            // set up DB pool to be used with web::Data<Pool> extractor
            .app_data(db_pool.clone())
            .app_data(base_url.clone())
            .service(echo)
            .service(health_check)
            .service(get_user)
    })
    .listen(listener)?
    .run();

    Ok(server)
}
