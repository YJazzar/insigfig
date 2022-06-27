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
    pub password: String,  // TODO: Turn this into a Secret object (dep: `secrecy = { version = "0.8", features = ["serde"] `)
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
            )
        }

        return format!(
            "postgresql://{}:{}@{}:{}/{}",
            self.username, self.password, self.host, self.port, self.database_name
        );
    }
}


pub fn get_configuration() -> Result<ApplicationConfiguration, config::ConfigError> {
    // Initialise our configuration reader
    let mut settings = config::Config::default();

    // Add configuration values from a file named `configuration`.
    // It will look for any top-level file with an extension
    // that `config` knows how to parse: yaml, json, etc.
    settings.merge(config::File::with_name("configuration"))?;

    // Try to convert the configuration values it read into
    // our Settings type
    settings.try_into()
}