use insigfig::core::{application::Application, config, logger};

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_file_name = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "local_config".to_owned());
    let config_settings = config::initialize_configuration(config_file_name);

    logger::setup_logger(config_settings.server_options.use_fancy_json_logging);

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
