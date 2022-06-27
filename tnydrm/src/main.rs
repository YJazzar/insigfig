use env_logger::Env;
use tnydrm::configuration::get_configuration;
use tnydrm::startup::Application;
use tnydrm_lib::tracing::{BunyanFormattingLayer, JsonStorageLayer};
use tracing::subscriber::set_global_default;
use tracing_subscriber::layer::SubscriberExt;
use tracing_subscriber::{EnvFilter, Registry};

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_settings =
        get_configuration().expect("Could not parse the configuration information");

    if config_settings.use_fancy_json_logging {
        // Check RUST_LOG for min log level, or fall back to info
        let env_filter =
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info"));

        let formatting_layer = BunyanFormattingLayer::new(
            "zero2prod".into(),
            // Output the formatted spans to stdout.
            std::io::stdout,
        );

        let subscriber = Registry::default()
            .with(env_filter)
            .with(JsonStorageLayer)
            .with(formatting_layer);

        // `set_global_default` can be used by applications to specify
        // what subscriber should be used to process spans.
        set_global_default(subscriber).expect("Failed to set subscriber");
    } else {
        env_logger::Builder::from_env(Env::default().default_filter_or("info")).init();
    }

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
