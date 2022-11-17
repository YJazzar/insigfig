use config::{Config, File, FileFormat};
use uuid::Uuid;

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
    pub pool_size: u32,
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

        return format!(
            "postgresql://{}:{}@{}:{}/{}",
            self.username, self.password, self.host, self.port, self.database_name
        );
    }
}

lazy_static::lazy_static! {
    static ref CONFIGURATION: ApplicationConfig = read_configuration(false);
    static ref CONFIGURATION_RAND: ApplicationConfig = read_configuration(true);
}

// // Gets a reference to the global configuration
// pub fn get_configuration() -> Arc<ApplicationConfig> {
//     Arc::clone(&CONFIGURATION)
// }

/// Reads in the config file.
/// * `randomize`: randomizes the SQL's db's name and the HTTP server's port (TODO: use this for unit tests)
fn read_configuration(randomize: bool) -> ApplicationConfig {
    let builder = Config::builder().add_source(File::new("configuration", FileFormat::Yaml));
    let config = builder
        .build()
        .expect("Could not create a configuration builder for some reason");

    let config: Result<ApplicationConfig, config::ConfigError> = config.try_deserialize();
    let mut config: ApplicationConfig =
        config.expect("Could not parse the configuration information");

    if randomize {
        config.database.database_name = Uuid::new_v4().to_string(); // Different database for each tests case
        config.rust_server.application_port = 0; // Use a random OS port
    }

    config
}

pub fn get_configuration(randomize: bool) -> ApplicationConfig {
    if randomize {
        return CONFIGURATION_RAND.clone();
    }

    return CONFIGURATION.clone();
}
