use std::sync::Arc;

use config::{Config, File, FileFormat};
use uuid::Uuid;

#[derive(Debug, serde::Deserialize, Clone)]
pub struct ApplicationConfiguration {
    pub database: DatabaseSettings,
    pub application_port: u16,
    pub host: String,
    pub use_fancy_json_logging: bool,
    pub blob_server: BlobServerSettings,
    pub redis_url: String,
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct DatabaseSettings {
    pub username: String,
    pub password: String, // TODO: Turn this into a Secret object (dep: `secrecy = { version = "0.8", features = ["serde"] `)
    pub port: u16,
    pub host: String,
    pub database_name: String,
    pub pool_size: u32,
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct BlobServerSettings {
    pub address: String,
    pub access_key: String,
    pub secret_key: String, // TODO: Turn this into a Secret object (dep: `secrecy = { version = "0.8", features = ["serde"] `)
}

impl DatabaseSettings {
    pub fn connection_string(&self, exclude_db_name: bool) -> String {
        if exclude_db_name {
            return format!(
                "postgresql://{}:{}@{}:{}/",
                self.username, self.password, self.host, self.port
            );
        }

        return format!(
            "postgresql://{}:{}@{}:{}/{}",
            self.username, self.password, self.host, self.port, self.database_name
        );
    }
}

lazy_static! {
    static ref CONFIGURATION: Arc<ApplicationConfiguration> = Arc::new(init_configuration());
    static ref CONFIGURATION_TEST: Arc<ApplicationConfiguration> = Arc::new(init_configuration_test());
}

// Gets a reference to the global configuration
pub fn get_configuration() -> Arc<ApplicationConfiguration> {
    Arc::clone(&CONFIGURATION)
}

// Should only be used in integration tests. This is to randomize the application port and database name (and any future requirements)
pub fn get_configuration_test() -> Arc<ApplicationConfiguration> {
    Arc::clone(&CONFIGURATION_TEST)
}

// Reads in the configuration file and randomizes port stuffs
fn init_configuration_test() -> ApplicationConfiguration {
    let builder = Config::builder().add_source(File::new("../configuration", FileFormat::Yaml));
    let config = builder
        .build()
        .expect("Could not create a configuration builder for some reason");

    let mut config: ApplicationConfiguration = config.try_deserialize().expect("Count not deserialize the config file");
    config.database.database_name = Uuid::new_v4().to_string(); // Different database for each tests case
    config.application_port = 0; // Use a random OS port
    config
}

fn init_configuration() -> ApplicationConfiguration {
    let builder = Config::builder().add_source(File::new("configuration", FileFormat::Yaml));
    let config = builder
        .build()
        .expect("Could not create a configuration builder for some reason");

    let config: Result<ApplicationConfiguration, config::ConfigError> = config.try_deserialize();
    config.expect("Could not parse the configuration information")
}
