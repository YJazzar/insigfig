use actix_web::http::Uri;
use aws_sdk_s3::{Client, Config, Credentials, Endpoint, Region};

pub async fn setup_min_io(access_key: &str, secret_key: &str, s3_host_url: &str) -> Client {
    let s3_uri = Uri::builder()
        .scheme("http")
        .authority(s3_host_url)
        .path_and_query("/")
        .build()
        .expect("Could not construct the URL to S3/Minio");

    let credentials = Credentials::new(access_key, secret_key, None, None, "");
    let config = Config::builder()
        .credentials_provider(credentials)
        .region(Region::new("us-east-1"))
        .endpoint_resolver(Endpoint::immutable(s3_uri))
        .build();
    let client = Client::from_conf(config);
    client
}
