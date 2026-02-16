pub mod common;

use crate::common::TestApp;

/// Makes sure a valid config file is being used for the test
#[test]
fn test_get_config() {
    let result = TestApp::initialize_test_config();
    assert!(!result.database.get_connection_string(false).is_empty());
    assert_ne!(!result.rust_server.application_port, 0);
}

/// Makes sure a valid config file is being used for the test
#[test]
fn test_read_schema_file() {
    let setup_tables_commands = std::fs::read_to_string("./schema.sql").unwrap();
    assert!(!setup_tables_commands.is_empty());
}

/// Makes sure the health_check endpoint is alive and well
#[tokio::test]
async fn health_check_works() {
    // Setup
    let app = TestApp::spawn_app().await;

    // Send request
    let response = app
        .mocked_client
        // Use the returned application address
        .get(&format!("{}/health_check", &app.address))
        .send()
        .await
        .expect("Failed to execute request.");

    // Assertions
    assert!(response.status().is_success());
    assert_eq!(Some(0), response.content_length());

    // Teardown
    app.tear_down().await;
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
