use std::sync::Arc;

use config::{Config, File, FileFormat};

#[derive(Debug, serde::Deserialize, Clone)]
pub struct ApplicationConfiguration {
    pub database: DatabaseSettings,
    pub application_port: u16,
    pub host: String,
    pub use_fancy_json_logging: bool,
    pub s3_address: String,
    pub s3_access_key_id: String,
    pub s3_secret_access_key: String,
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

pub fn get_configuration_test() -> Result<ApplicationConfiguration, config::ConfigError> {
    let builder = Config::builder()
        .set_default("default", "1")?
        .add_source(File::new("../configuration", FileFormat::Yaml));
    let config = builder.build()?;
    config.try_deserialize()
}

lazy_static! {
    static ref CONFIGURATION: Arc<ApplicationConfiguration> = Arc::new(init_configuration());
}

fn init_configuration() -> ApplicationConfiguration {
    let builder = Config::builder().add_source(File::new("configuration", FileFormat::Yaml));
    let config = builder
        .build()
        .expect("Could not create a configuration builder for some reason");

    let config: Result<ApplicationConfiguration, config::ConfigError> = config.try_deserialize();
    config.expect("Could not parse the configuration information")
}

pub fn get_configuration() -> Arc<ApplicationConfiguration> {
    // let builder = Config::builder()
    //     .set_default("default", "1")?
    //     .add_source(File::new("configuration", FileFormat::Yaml));
    // let config = builder.build()?;

    // config.try_deserialize()
    Arc::clone(&CONFIGURATION)
}
