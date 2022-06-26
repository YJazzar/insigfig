// use crate::authentication::reject_anonymous_users;
// use crate::configuration::{DatabaseSettings, Settings};
// use crate::email_client::EmailClient;
// use crate::routes::{
//     admin_dashboard, change_password, change_password_form, confirm, health_check, home, log_out,
//     login, login_form, publish_newsletter, publish_newsletter_form, subscribe,
// };
// use actix_session::storage::RedisSessionStore;
// use actix_session::SessionMiddleware;
// use actix_web::cookie::Key;
use actix_web::dev::Server;
// use actix_web::web::Data;
// use actix_web::{web, App, HttpServer};
// use actix_web_flash_messages::storage::CookieMessageStore;
// use actix_web_flash_messages::FlashMessagesFramework;
// use actix_web_lab::middleware::from_fn;
// use secrecy::{ExposeSecret, Secret};
// use sqlx::postgres::PgPoolOptions;
// use sqlx::PgPool;
use std::net::TcpListener;
use actix_web::{App, HttpResponse, HttpServer, middleware, Responder, web};
use actix_web::web::Data;
use diesel::{PgConnection, r2d2};
use diesel::r2d2::{ConnectionManager, Pool};
use tracing_actix_web::TracingLogger;
use crate::configuration::{ApplicationConfiguration, DatabaseSettings};
use crate::core::{echo, get_user, health_check};
// use tracing_actix_web::TracingLogger;

pub struct Application {
    port: u16,
    server: Server,
}

impl Application {
    pub async fn build(configuration: ApplicationConfiguration) -> Result<Self, anyhow::Error> {
        let connection_pool = get_connection_pool(&configuration.database);

        let address = Application::get_address(&configuration);
        let listener = TcpListener::bind(&address)?;
        let port = listener.local_addr().unwrap().port();
        let server = create_server(listener, connection_pool, address).await?;

        Ok(Self { port, server,})
    }

    pub fn port(&self) -> u16 {
        self.port
    }

    pub async fn run_until_stopped(self) -> Result<(), std::io::Error> {
        self.server.await
    }

    pub fn get_address(config: &ApplicationConfiguration) -> String {
        return format!("{}:{}", config.host, config.application_port);
    }
}

pub type DbPoolConnections = Pool<ConnectionManager<PgConnection>>;

pub fn get_connection_pool(db_config: &DatabaseSettings) -> DbPoolConnections {
    let manager = ConnectionManager::<PgConnection>::new(db_config.connection_string(false));

    // https://github.com/diesel-rs/diesel/discussions/2947 to track why max_size is small
    let pool = r2d2::Pool::builder()
        .max_size(1)
        .build(manager)
        .expect("Failed to create pool.");

    tracing::info!("Created database connection pool");

    return pool;
}

pub fn run_migrations(connection: PgConnection) {
    tracing::info!("Running database migrations");
    embed_migrations!();
    embedded_migrations::run_with_output(&connection, &mut std::io::stdout());
    tracing::info!("Finished running database migrations");
}

pub struct ApplicationBaseUrl(pub String);

async fn create_server(
    listener: TcpListener,
    db_pool: DbPoolConnections,
    base_url: String,
) -> Result<Server, anyhow::Error> {
    let db_pool = Data::new(db_pool);
    let base_url = Data::new(ApplicationBaseUrl(base_url));

    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            .wrap(TracingLogger::default())
            .wrap(middleware::Logger::default())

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
