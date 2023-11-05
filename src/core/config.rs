use config::{Config, File, FileFormat};
use uuid::Uuid;

use std::sync::Mutex;

#[derive(Debug, serde::Deserialize, Clone)]
pub struct ApplicationConfig {
    pub react_server: ServerConfig,
    pub rust_server: ServerConfig,
    pub database: DatabaseSettings,
    pub blob_server: BlobServerSettings,
    pub kratos: KratosSettings,
    pub use_fancy_json_logging: bool,
    pub dev_mode: Option<bool>,
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct ServerConfig {
    pub application_port: u16,
    pub host: String,
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct DatabaseSettings {
    pub username: String,
    pub password: String, // TODO: Turn this into a Secret object (dep: `secrecy = { version = "0.8", features = ["serde"] `)
    pub port: u16,
    pub host: String,
    pub database_name: String,
    pub max_connections: u32,
    pub min_connections: u32,
    pub acquire_timeout: u64,   // in seconds
    pub max_conn_lifetime: u64, // in seconds
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct BlobServerSettings {
    pub address: String,
    pub access_key: String,
    pub secret_key: String, // TODO: Turn this into a Secret object (dep: `secrecy = { version = "0.8", features = ["serde"] `)
}

#[derive(Debug, serde::Deserialize, Clone)]
pub struct KratosSettings {
    pub public_address: String,
    pub admin_address: String,
}

// Helper function to generate the database connection string.
impl DatabaseSettings {
    pub fn get_connection_string(&self, exclude_db_name: bool) -> String {
        if exclude_db_name {
            return format!(
                "postgresql://{}:{}@{}:{}/",
                self.username, self.password, self.host, self.port
            );
        }

        format!(
            "postgresql://{}:{}@{}:{}/{}",
            self.username, self.password, self.host, self.port, self.database_name
        )
    }
}

// lazy_static::lazy_static! {
//     static ref CONFIGURATION: Mutex<Option<ApplicationConfig>> = Mutex::new(None);
// }

/// Reads in the config file.
/// * `is_running_unit_tests`: randomizes the SQL's db's name and the HTTP server's port (TODO: use this for unit tests)
pub fn read_configuration(
    config_file_name: String,
    is_running_unit_tests: bool,
) -> ApplicationConfig {
    let builder = Config::builder().add_source(File::new(&config_file_name, FileFormat::Yaml));
    let config = builder
        .build()
        .expect("Could not create a configuration builder for some reason");

    let config: Result<ApplicationConfig, config::ConfigError> = config.try_deserialize();
    let mut config: ApplicationConfig =
        config.expect("Could not parse the configuration information");

    if is_running_unit_tests {
        config.database.database_name = Uuid::new_v4().to_string(); // Different database for each tests case
        config.rust_server.application_port = 0; // Use a random OS port
    }

    config
}

// // Retrieves the configuration file that was read in when the server was first starting up.
// // If this function is called before setup_configuration() is called, this function WILL panic
// pub fn get_configuration() -> ApplicationConfig {
//     CONFIGURATION
//         .expect("The server was somehow started without a configuration file (or perhaps a corrupted one). Terminating server...")
//         .clone()
// }
