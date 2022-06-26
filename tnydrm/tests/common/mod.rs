use diesel::{Connection, PgConnection, r2d2};
use diesel::connection::SimpleConnection;
use diesel::r2d2::{ConnectionManager, Pool};
use diesel_migrations::embed_migrations;
use uuid::Uuid;
use tnydrm::configuration;
use tnydrm::configuration::{ApplicationConfiguration, DatabaseSettings, get_configuration};
use tnydrm::startup::{Application, DbPoolConnections, get_connection_pool};


// // Ensure that the `tracing` stack is only initialised once using `once_cell`
// static TRACING: Lazy<()> = Lazy::new(|| {
//     // let default_filter_level = "info".to_string();
//     // let subscriber_name = "tests".to_string();
//     // if std::env::var("TEST_LOG").is_ok() {
//     //     let subscriber = get_subscriber(subscriber_name, default_filter_level, std::io::stdout);
//     //     init_subscriber(subscriber);
//     // } else {
//     //     let subscriber = get_subscriber(subscriber_name, default_filter_level, std::io::sink);
//     //     init_subscriber(subscriber);
//     // };
// });

pub struct TestApp {
    pub address: String,
    pub port: u16,
    pub db_pool: DbPoolConnections,
}
impl TestApp {

}

pub async fn spawn_app() -> TestApp {
    // Lazy::force(&TRACING);

    // Randomise configuration to ensure tests isolation
    let configuration: ApplicationConfiguration = {
        let mut c = get_configuration().expect("Failed to read configuration.");
        c.database.database_name = Uuid::new_v4().to_string();  // Different database for each tests case
        c.application_port = 0;                                 // Use a random OS port
        c
    };

    // Create and migrate the database
    create_database(&configuration.database).await;

    // Launch the application as a background task
    let application = Application::build(configuration.clone())
        .await
        .expect("Failed to build application.");
    let application_port = application.port();
    let _ = tokio::spawn(application.run_until_stopped());

    let test_app = TestApp {
        address: format!("http://localhost:{}", application_port),
        port: application_port,
        db_pool: get_connection_pool(&configuration.database),
    };

    test_app
}

async fn create_database(config: &DatabaseSettings) {
    // Create database
    let conn = PgConnection::establish(&config.connection_string(true)).expect("Failed to connect to Postgres");
    conn.batch_execute(&format!(r#"CREATE DATABASE "{}";"#, config.database_name));

    // Confirm that we can connect to the database
    PgConnection::establish(&config.connection_string(false)).expect("Failed to connect to Postgres");
}