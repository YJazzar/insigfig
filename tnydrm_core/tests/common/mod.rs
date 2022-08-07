use diesel::connection::SimpleConnection;
use diesel::{Connection, PgConnection};
use tnydrm::core::application::Application;
use tnydrm::core::database_helpers::get_connection_pool;
use tnydrm::core::DbPoolConnections;
use tnydrm_lib::configuration::{get_configuration, ApplicationConfiguration, DatabaseSettings};
use uuid::Uuid;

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
impl TestApp {}

pub async fn spawn_app() -> TestApp {
    // Lazy::force(&TRACING);

    // Randomize configuration to ensure tests isolation
    let configuration: ApplicationConfiguration = get_config_and_randomize();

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

fn get_config_and_randomize() -> ApplicationConfiguration {
    let mut config = get_configuration().expect("Failed to read configuration.");
    config.database.database_name = Uuid::new_v4().to_string(); // Different database for each tests case
    config.application_port = 0; // Use a random OS port
    return config;
}

async fn create_database(config: &DatabaseSettings) {
    // Create database
    let conn = PgConnection::establish(&config.connection_string(true))
        .expect("Failed to connect to Postgres");
    let result = conn.batch_execute(&format!(r#"CREATE DATABASE "{}";"#, config.database_name));
    result.unwrap_or_else(|err| panic!("{:#?}", err));

    // Confirm that we can connect to the database
    PgConnection::establish(&config.connection_string(false))
        .expect("Failed to connect to Postgres");
}
