use config::{Config, File, FileFormat};

#[derive(Debug, serde::Deserialize, Clone)]
pub struct ApplicationConfiguration {
    pub database: DatabaseSettings,
    pub application_port: u16,
    pub host: String,
    pub use_fancy_json_logging: bool,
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

pub fn get_configuration() -> Result<ApplicationConfiguration, config::ConfigError> {
    let builder = Config::builder()
        .set_default("default", "1")?
        .add_source(File::new("configuration", FileFormat::Yaml));
    let config = builder.build()?;

    config.try_deserialize()
}
