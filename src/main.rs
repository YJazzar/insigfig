use insigfig::core::{application::Application, config, logger};

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_settings = config::get_configuration(false);

    logger::setup_logger(config_settings.use_fancy_json_logging);

    tracing::info!("Configuration read in: {:#?}", config_settings);
    tracing::info!(
        "Database URL: {:#?}",
        config_settings.database.get_connection_string(false)
    );

    // Launch the application as a background task
    let application = Application::build(config_settings.clone())
        .await
        .expect("Failed to build application.");
    tracing::info!(
        "Starting server at: http://localhost:{}",
        config_settings.rust_server.application_port
    );

    application.run().await
}
