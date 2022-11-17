use insigfig::core::{
    application::Application,
    config::{get_configuration, ApplicationConfig},
};

pub struct TestApp {
    pub address: String,
    pub port: u16,
    pub config: ApplicationConfig,
    // pub db_pool: DbPoolConnections,
}
impl TestApp {}

pub async fn spawn_app() -> TestApp {
    // Randomize configuration to ensure tests isolation
    let configuration = get_configuration(true).clone();

    // Create and migrate the database
    // create_database(&configuration.database).await;

    // Launch the application as a background task
    let application = Application::build(configuration.clone())
        .await
        .expect("Failed to build application.");
    let application_port = application.get_port();
    let _ = tokio::spawn(application.run());

    let test_app = TestApp {
        address: format!("http://localhost:{}", application_port),
        port: application_port,
        config: configuration,
        // db_pool: get_connection_pool(&configuration.database),
    };

    test_app
}
