use crate::tracing::{BunyanFormattingLayer, JsonStorageLayer};
use env_logger::Env;
use tracing::subscriber::set_global_default;
use tracing_subscriber::layer::SubscriberExt;
use tracing_subscriber::{EnvFilter, Registry};

pub fn setup_logger(use_fancy_json_logging: bool) {
    if use_fancy_json_logging {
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
}
