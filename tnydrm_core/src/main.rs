use shadow::shadow_gen;
use tnydrm::core::application::Application;
use tnydrm_lib::configuration::get_configuration;
use tnydrm_lib::logging::setup_logger;
// use shadow::shadow_gen; 

#[shadow_gen ( Output = "test" ) ]
#[allow(dead_code)]
fn test_fn(t: &mut String) {
    println!("{}", t);
}


#[actix_web::main]
async fn main() -> std::io::Result<()> {
    let config_settings =
        get_configuration().expect("Could not parse the configuration information");

    setup_logger(config_settings.use_fancy_json_logging);

    tracing::info!("Configuration read in: {:#?}", config_settings);
    tracing::info!(
        "Database URL: {:#?}",
        config_settings.database.connection_string(false)
    );

    // Launch the application as a background task
    let application = Application::build(config_settings.clone())
        .await
        .expect("Failed to build application.");
    tracing::info!(
        "Starting server at: http://localhost:{}",
        config_settings.application_port
    );

    application.run_until_stopped().await
}


// fn main()  {
//     let token = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c";
//     let token ="eyJhbGciOiJSUzI1NiIsImtpZCI6IjFhZjYwYzE3ZTJkNmY4YWQ1MzRjNDAwYzVhMTZkNjc2ZmFkNzc3ZTYiLCJ0eXAiOiJKV1QifQ.eyJpc3MiOiJodHRwczovL3NlY3VyZXRva2VuLmdvb2dsZS5jb20vYm90YW5pY2FkYXNoIiwiYXVkIjoiYm90YW5pY2FkYXNoIiwiYXV0aF90aW1lIjoxNjUxOTg0MDQyLCJ1c2VyX2lkIjoiMmUwWWVNYlFvclNRSTNUMnBaY3V0cDRmbFR3MSIsInN1YiI6IjJlMFllTWJRb3JTUUkzVDJwWmN1dHA0ZmxUdzEiLCJpYXQiOjE2NTkzMTkzNjEsImV4cCI6MTY1OTMyMjk2MSwiZW1haWwiOiJzZmp6enIwQG91dGxvb2suY29tIiwiZW1haWxfdmVyaWZpZWQiOmZhbHNlLCJmaXJlYmFzZSI6eyJpZGVudGl0aWVzIjp7ImVtYWlsIjpbInNmanp6cjBAb3V0bG9vay5jb20iXX0sInNpZ25faW5fcHJvdmlkZXIiOiJwYXNzd29yZCJ9fQ.QKdXSuCoZahQ2o2-frr9JYVfwW5QBRWtuCJhvG5nNjIY57LPsF-tsNNybJ2R96sRiOFft-4mzWklu5b4YlrAC03OT5mpSerA9QoUMIt5prACphEN9SyoCdv4wOy5zOSQo0rBhtsDWzavjxOGkoqBRf8Un-DY84IU9OJENI-zL2S2kTgoedD2qxsjTFDPZ1zqjnNsimXfJpProS2PDlIwkPYIzg_PvnxKFNs9wOQhEdG98lDOpcMHsT1rt22YaSCF7EeUISBaO_Ts1nh2fnnVjCVHNjKPBVo8mssmV_UdIUsrxUvA7-YHTFRia4mFwxT_Bs6zDw-iuPLj3Coqj9pI-A";
//     let token = token.to_owned();
//     println!("{:#?}", verify(&token));
//     return; 
// }
