mod common;

use crate::common::spawn_app;

#[tokio::test]
async fn health_check_works() {
    // Arrange
    let app = spawn_app().await;
    let client = reqwest::Client::new();

    // Act
    let response = client
        // Use the returned application address
        .get(&format!("{}/health_check", &app.address))
        .send()
        .await
        .expect("Failed to execute request.");

    // panic!("{}/health_check \n {:#?}", &app.address, response);

    // Assert
    assert!(response.status().is_success());
    assert_eq!(Some(0), response.content_length());
}

#[test]
fn test_get_config() {
    let result = rs_server::core::config::read_configuration(true);
    assert!(!result.database.get_connection_string(false).is_empty());
    assert_ne!(!result.rust_server.application_port, 0);
}
