use std::net::TcpListener;
use tnydrm::run;


#[tokio::main]
async fn main() -> std::io::Result<()> {
    // Get a port assignment
    let listener= TcpListener::bind("127.0.0.1:8000").expect("Failed to bind to port 8000");

    // Start the server
    tnydrm::run(listener)?.await
}