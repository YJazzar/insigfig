use tokio::task::JoinHandle;

use env_logger::Env;
use insigfig::core::{
    application::Application,
    config::{read_configuration, ApplicationConfig},
};
use rand::{distributions::Alphanumeric, Rng};
use sqlx::{postgres::PgPoolOptions, Pool, Postgres};

pub static UNIT_TEST_CONFIG_FILE_NAME: &str = "unit_test_config";

pub struct TestApp {
    server_process: JoinHandle<Result<(), std::io::Error>>,
    pub mocked_client: reqwest::Client,
    pub address: String,
    pub port: u16,
    pub config: ApplicationConfig,
    pub db: Pool<Postgres>,
}
impl TestApp {
    /// Creates a TestApp which does the following:
    ///     - Creates the database and connections
    ///     - Creates the insigfig server and spawns a process for it
    ///     - Creates a mocked client that unit tests can then use to execute http requests
    pub async fn spawn_app() -> TestApp {
        // Randomize configuration to ensure tests isolation
        let configuration = TestApp::initialize_test_config();

        env_logger::Builder::from_env(Env::default().default_filter_or("debug"))
            .is_test(true)
            .init();

        // Create and migrate the database
        // create_database(&configuration.database).await;
        let database = TestApp::initialize_test_db(&configuration)
            .await
            .expect("Failed to connect to the test database.");

        // Launch the application as a background task
        let application = Application::build(configuration.clone())
            .await
            .expect("Failed to build application.");

        let application_port = application.get_port();
        let server_process = tokio::spawn(application.run());

        let test_app = TestApp {
            server_process,
            mocked_client: reqwest::Client::new(),
            address: format!("http://localhost:{}", application_port),
            port: application_port,
            config: configuration,
            db: database,
        };

        test_app
    }

    /// Gracefully terminates the server. Will also clean up the test database initialized for the TestApp
    pub async fn tear_down(&self) {
        self.db.close().await;
        self.server_process.abort();
        self.tear_down_database().await;
    }

    pub fn initialize_test_config() -> ApplicationConfig {
        let mut config = read_configuration(UNIT_TEST_CONFIG_FILE_NAME.to_owned()).clone();

        let random_db_name: String = rand::thread_rng()
            .sample_iter(&Alphanumeric)
            .take(7)
            .map(char::from)
            .collect();
        let random_db_name = random_db_name.to_lowercase();

        config.database.database_name = format!("unit_tests_{}", random_db_name); // Different database for each tests case
        config.rust_server.application_port = 0; // Use a random OS port

        return config;
    }

    // Copied to match the function in the real code, but doesn't connect to a specific database
    async fn initialize_test_db(config: &ApplicationConfig) -> Result<sqlx::PgPool, sqlx::Error> {
        let db_config = &config.database;

        tracing::info!(
            "Connecting to postgres create the database: {}",
            db_config.database_name
        );
        let pool = TestApp::connect_to_postgres(&config).await?;

        // Create the database
        let create_command = format!("CREATE DATABASE {};", config.database.database_name);
        let result = sqlx::query(&create_command).execute(&pool).await?;
        tracing::debug!("Create command response: {:#?}", result);
        pool.close().await; // Close out the pool since now we can just connect to the actual database

        let connection_string = format!(
            "postgres://{}:{}@{}/{}",
            db_config.username, db_config.password, db_config.host, db_config.database_name
        );
        tracing::info!(
            "Connecting to database with connection string: {}",
            connection_string
        );
        let pool = PgPoolOptions::new()
            .max_connections(db_config.max_connections)
            .min_connections(db_config.min_connections)
            .acquire_timeout(std::time::Duration::from_secs(db_config.acquire_timeout))
            .max_lifetime(std::time::Duration::from_secs(db_config.max_conn_lifetime))
            .connect(&connection_string)
            .await?;

        // Create all the tables needed
        let setup_tables_commands = std::fs::read_to_string("./schema.sql")?;
        let commands = setup_tables_commands.split("CREATE");
        for command in commands.into_iter() {
            let actual_command = format!("CREATE {}", command); 
            let command_result = sqlx::query(&actual_command)
                .persistent(false)
                .execute(&pool)
                .await;
            tracing::debug!("Command result: {:#?}", command_result);
        }
        tracing::debug!("Finished setting up all tables.");

        Ok(pool)
    }

    async fn tear_down_database(&self) {
        let pool = TestApp::connect_to_postgres(&self.config)
            .await
            .expect("Failed to connect to database during database tear_down.");
        let create_command = format!(
            "DROP DATABASE {} with (FORCE);",
            self.config.database.database_name
        );
        let _ = sqlx::query(&create_command).execute(&pool).await;
    }

    async fn connect_to_postgres(config: &ApplicationConfig) -> Result<sqlx::PgPool, sqlx::Error> {
        let db_config = &config.database;

        let connection_string = format!(
            "postgres://{}:{}@{}",
            db_config.username, db_config.password, db_config.host
        );
        let pool = PgPoolOptions::new()
            .max_connections(1)
            .acquire_timeout(std::time::Duration::from_secs(db_config.acquire_timeout))
            .max_lifetime(std::time::Duration::from_secs(db_config.max_conn_lifetime))
            .connect(&connection_string)
            .await;

        pool
    }
}
