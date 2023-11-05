mod common;

use crate::common::{spawn_app, UNIT_TEST_CONFIG_FILE_NAME};

#[tokio::test]
async fn health_check_works() {
    // Setup
    let app = spawn_app().await;
    let client = reqwest::Client::new();

    // Send request
    let response = client
        // Use the returned application address
        .get(&format!("{}/health_check", &app.address))
        .send()
        .await
        .expect("Failed to execute request.");

    assert!(response.status().is_success());
    assert_eq!(Some(0), response.content_length());
}

// #[tokio::test]
// async fn register_kratos() {
//     let client = reqwest::Client::new();

//     let mut request_headers = header::HeaderMap::new();
//     request_headers.insert(
//         header::COOKIE,
//         header::HeaderValue::from_static("key1=value1;key2=value2;key3=value3"),
//     );
//     let client = reqwest::blocking::ClientBuilder::new()
//         .default_headers(request_headers)
//         .cookie_store(true)
//         .build().unwrap();

//     // Act
//     let response = client
//         // Use the returned application address
//         .get(&format!("{}/health_check", &app.address))
//         .send()
//         .await
//         .expect("Failed to execute request.");

//     // panic!("{}/health_check \n {:#?}", &app.address, response);

//     // Assert
//     assert!(response.status().is_success());
//     assert_eq!(Some(0), response.content_length());
// }

#[test]
fn test_get_config() {
    let result =
        insigfig::core::config::read_configuration(UNIT_TEST_CONFIG_FILE_NAME.to_owned(), true);
    assert!(!result.database.get_connection_string(false).is_empty());
    assert_ne!(!result.rust_server.application_port, 0);
}
