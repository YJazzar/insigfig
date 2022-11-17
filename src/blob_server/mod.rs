use actix_web::http;
use aws_sdk_s3::{Client, Config, Credentials, Endpoint, Region};

use crate::{core::config::BlobServerSettings, utils::insigerror::InSigError};

#[derive(Clone)]
pub struct BlobServer {
    minio_client: Client,
}
impl BlobServer {
    /// Starts a connection to minio connection -> runs on startup
    pub async fn setup(settings: BlobServerSettings) -> BlobServer {
        let s3_uri = http::Uri::builder()
            .scheme("http")
            .authority(settings.address)
            .path_and_query("/")
            .build()
            .expect("Could not construct the URL to S3/Minio");

        let credentials =
            Credentials::new(settings.access_key, settings.secret_key, None, None, "");
        let config = Config::builder()
            .credentials_provider(credentials)
            .region(Region::new("us-east-1"))
            .endpoint_resolver(Endpoint::immutable(s3_uri))
            .build();

        BlobServer {
            minio_client: Client::from_conf(config),
        }
    }

    /// Creates a new bucket dedicated to the user
    /// - `user_id`: The ID of the user. Will be used as the name of the bucket
    ///
    /// returns either:
    /// - `Ok(String)`: Where the String represents the location of the bucket as reported in minio
    /// - `Err(InSigError)`: On failure
    pub async fn create_user_buckets(&self, user_id: &String) -> Result<String, InSigError> {
        // Create the minio bucket for the user
        let result = self
            .minio_client
            .create_bucket()
            .bucket(user_id.clone())
            .send()
            .await
            .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

        let bucket_location = result
            .location()
            .ok_or_else(|| InSigError::from_str("Could not create a user bucket"))?;

        Ok(String::from(bucket_location))
    }
}
