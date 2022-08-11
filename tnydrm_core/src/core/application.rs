use actix_web::dev::Server;
use std::net::TcpListener;
use tnydrm_lib::{configuration::ApplicationConfiguration, database_setup::get_connection_pool};

use super::server_startup::create_server;

pub struct Application {
    port: u16,
    server: Server,
}

impl Application {
    pub async fn build(configuration: ApplicationConfiguration) -> Result<Self, anyhow::Error> {
        let connection_pool = get_connection_pool(&configuration.database);

        let address = Application::get_address(&configuration);
        let listener = TcpListener::bind(&address)?;
        let port = listener.local_addr().unwrap().port();
        let server = create_server(listener, connection_pool, address).await?;

        Ok(Self { port, server })
    }

    pub fn port(&self) -> u16 {
        self.port
    }

    pub async fn run_until_stopped(self) -> Result<(), std::io::Error> {
        self.server.await
    }

    pub fn get_address(config: &ApplicationConfiguration) -> String {
        return format!("{}:{}", config.host, config.application_port);
    }
}
