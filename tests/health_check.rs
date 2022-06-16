use std::net::TcpListener;
use tnydrm::run;

#[tokio::test]
async fn health_check_works() {

    let address = spawn_app();
    let client = reqwest::Client::new();

    // Test end-point
    let response = client
        .get(format!("{}/health_check", address))
        .send()
        .await
        .expect("Failed to execute request.");
    assert!(response.status().is_success());
    assert_eq!(Some(0), response.content_length());
}


fn spawn_app() -> String {
    // Get a random port assignment
    let listener= TcpListener::bind("127.0.0.1:0").expect("Failed to bind to random port");
    let port = listener.local_addr().unwrap().port();

    // Start the server
    let server = tnydrm::run(listener).expect("Failed to bind address");
    let _ = tokio::spawn(server);

    format!("http://127.0.0.1:{}", port)
}
