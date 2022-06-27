use tnydrm::core::application::Application;
use tnydrm_lib::configuration::get_configuration;
use tnydrm_lib::logging::setup_logger;

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_settings =
        get_configuration().expect("Could not parse the configuration information");

    setup_logger(config_settings.use_fancy_json_logging);

    tracing::info!("Configuration read in: {:#?}", config_settings);
    tracing::info!(
        "Database URL: {:#?}",
        config_settings.database.connection_string(false)
    );

    // Launch the application as a background task
    let application = Application::build(config_settings.clone())
        .await
        .expect("Failed to build application.");
    tracing::info!(
        "Starting server at: http://localhost:{}",
        config_settings.application_port
    );

    application.run_until_stopped().await
}
