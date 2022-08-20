mod common;

use tnydrm_lib::configuration::get_configuration_test;

use crate::common::spawn_app;

#[test]
fn test_fn() {
    assert_eq!(1, 1);
}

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
    let result = get_configuration_test();
    assert!(result.clone().database.connection_string(false).len() > 0);
}
