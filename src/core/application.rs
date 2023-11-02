use crate::blob_server::BlobServer;
use crate::core::config::{ApplicationConfig, ServerConfig};
use crate::routers;
use actix_cors::Cors;
use actix_web::web::Data;
use actix_web::{dev::Server, http, App, HttpServer};
use sea_orm::{ConnectOptions, Database};
use std::net::TcpListener;
use std::time::Duration;
use tracing_actix_web::TracingLogger;
use sqlx::postgres::PgPoolOptions;

pub struct Application {
    _port: u16, // Stored here for the actual port the server gets bound to (should only be used for unit tests)
    _server: Server,
}

impl Application {
    /// Used to setup the actix web server based on the configuration options passed in
    pub async fn build(config: ApplicationConfig) -> Result<Self, anyhow::Error> {
        // Setup the server's address and port by acquiring a port if needed
        let address = Application::get_address(&config.rust_server);
        let listener = TcpListener::bind(&address)?;
        let port = listener.local_addr().unwrap().port();

        // Create the rest of the server
        let server = Application::create_server(listener, config).await?;

        Ok(Self {
            _port: port,
            _server: server,
        })
    }

    /// After the server definition is built, this function will actually run the server.
    pub async fn run(self) -> Result<(), std::io::Error> {
        self._server.await
    }

    /// Used for unit tests only (where ports are randomly assigned)
    pub fn get_port(&self) -> u16 {
        self._port
    }

    ////// Private helper functions

    /// helper function: Formats the server's address as a link
    fn get_address(config: &ServerConfig) -> String {
        format!("{}:{}", config.host, config.application_port)
    }

    /// Creates the actual actix server
    async fn create_server(
        listener: TcpListener,
        config: ApplicationConfig,
    ) -> Result<Server, anyhow::Error> {
        // Create the connection to any databases needed
        let minio_client = Data::new(BlobServer::setup(config.blob_server.clone()).await);
        // let old_postgres_client = Data::new(Application::get_database_connection(&config).await.expect(
        //     "Something went wrong when trying to connect to the database. Check your configuration (NOTE: this is the SEA ORM connection)",
        // ));
        let postgres_client = Data::new(Application::get_database_connection(&config).await.expect(
            "Something went wrong when trying to connect to the database. Check your configuration (from sqlx)",
        ));
        let application_config = Data::new(config.clone());

        // Capture `connection` from the surrounding environment
        let server = HttpServer::new(move || {
            let app_factory = App::new();

            // Set up DB pool to be used with web::Data<Pool> extractor
            let app_factory = app_factory.app_data(minio_client.clone());
            // let app_factory = app_factory.app_data(old_postgres_client.clone());
            let app_factory = app_factory.app_data(postgres_client.clone());
            let app_factory = app_factory.app_data(application_config.clone());

            // Setup middleware layers
            let mut app_factory = app_factory
                .wrap(Application::get_cors_middleware(&config.react_server))
                .wrap(TracingLogger::default());
            // .wrap(middleware::Logger::default())

            // Register all our lovely routes
            let routers: Vec<routers::FunctionRouter> = routers::get_all_routes();
            for router in routers {
                app_factory = app_factory.configure(router)
            }

            app_factory
        })
        .listen(listener)?
        .run();

        Ok(server)
    }

    // #TODO: delete once sqlx is fully swapped out
    async fn get_database_connection_old(
        config: &ApplicationConfig,
    ) -> Result<sea_orm::DatabaseConnection, sea_orm::DbErr> {
        let db = &config.database;
        let connection_string = format!(
            "postgres://{}:{}@{}/{}",
            db.username, db.password, db.host, db.database_name
        );
        tracing::info!("Database connection string: {}", connection_string);

        let mut opt = ConnectOptions::new(connection_string);
        opt.max_connections(100)
            .min_connections(5)
            .connect_timeout(Duration::from_secs(8))
            .acquire_timeout(Duration::from_secs(8))
            .idle_timeout(Duration::from_secs(8))
            .max_lifetime(Duration::from_secs(8))
            .sqlx_logging(true)
            .sqlx_logging_level(log::LevelFilter::Info)
            .set_schema_search_path("my_schema".into()); // Setting default PostgreSQL schema

        return Database::connect(opt).await;
    }

    async fn get_database_connection(
        config: &ApplicationConfig,
    ) -> Result<sqlx::PgPool, sqlx::Error> {

        let db = &config.database;
        let connection_string = format!(
            "postgres://{}:{}@{}/{}",
            db.username, db.password, db.host, db.database_name
        );
        tracing::info!("Database connection string: {}", connection_string);

        let pool = PgPoolOptions::new()
            .max_connections(db.max_connections)
            .min_connections(db.min_connections)
            .acquire_timeout(std::time::Duration::from_secs(db.acquire_timeout))
            .max_lifetime(std::time::Duration::from_secs(db.max_conn_lifetime))
            .connect(&connection_string).await?;

        return Ok(pool);
    }

    /**
     * Sets up the CORS policy
     */
    fn get_cors_middleware(react_server: &ServerConfig) -> Cors {
        Cors::default()
            .allowed_origin(&Application::get_address(react_server))
            .allowed_methods(vec!["GET", "POST", "PUT"])
            .allowed_headers(vec![http::header::AUTHORIZATION, http::header::ACCEPT])
            .allowed_header(http::header::CONTENT_TYPE)
            .supports_credentials()
            .max_age(3600)
        // Cors::permissive() // Use this if cors becomes a problem again
    }
}
