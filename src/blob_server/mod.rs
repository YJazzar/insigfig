use std::time::SystemTime;

use actix_web::web::Payload;
use actix_web::{
    http,
    web::{self},
};
use aws_sdk_s3::types::ByteStream;
use aws_sdk_s3::{Client, Config, Credentials, Endpoint, Region};
use aws_smithy_http::body::SdkBody;
use chrono::{DateTime, Utc};
use futures_util::StreamExt;
use http_body::combinators::BoxBody;

use crate::{core::config::BlobServerSettings, utils::insigerror::InSigError};
// use aws_sdk_s3::body::SdkBody;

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
            .or_else(|err| Err(InSigError::build("Could not create a user bucket").msg("Most likely there are some stale API keys, or the user ID was not retrieved correctly").error_obj(Box::new(err))))?;

        let bucket_location = result.location().ok_or_else(|| {
            InSigError::build("Could not get the location of the new bucket")
                .msg("Not sure when this would ever fail if bucket creation didn't fail")
        })?;

        Ok(String::from(bucket_location))
    }

    pub async fn upload_blob(
        &self,
        _user_id: &String,
        mut _payload: web::Payload,
    ) -> Result<(), InSigError> {
        // let wrapped_payload = PayloadWrapper {
        //     inner_payload: payload,
        // };

        // Get the filepath to use
        // let now = SystemTime::now();
        // let now: DateTime<Utc> = now.into();
        // let now = format!("{}", now.to_rfc3339());

        // let bb = BoxBody::new(wrapped_payload);
        // let sdkBody = SdkBody::from_dyn(bb);
        // let stream = ByteStream::new(sdkBody);

        // let t = self
        //     .minio_client
        //     .put_object()
        //     .body(stream)
        //     .key(now)
        //     .bucket(user_id)
        //     .send()
        //     .await
        //     .or_else(|err| Err(InSigError::build("Error").error_obj(Box::new(err))))?;

        return Ok(());
    }
}

struct PayloadWrapper {
    pub inner_payload: Payload,
}
impl http_body::Body for PayloadWrapper {
    type Data = actix_web::web::Bytes;

    type Error = actix_web::error::PayloadError;
    // type Error = Box<(dyn StdError + Send + Sync + 'static)>;

    // Attempt to pull out the next data buffer of this stream.
    fn poll_data(
        self: std::pin::Pin<&mut Self>,
        cx: &mut std::task::Context<'_>,
    ) -> std::task::Poll<Option<Result<Self::Data, Self::Error>>> {
        let ip = self.get_mut().inner_payload.poll_next_unpin(cx);
        // let next = ip.next().into();
        // todo!()
        return ip;
    }

    fn poll_trailers(
        self: std::pin::Pin<&mut Self>,
        cx: &mut std::task::Context<'_>,
    ) -> std::task::Poll<Result<Option<reqwest::header::HeaderMap>, Self::Error>> {
        std::task::Poll::Ready(Ok(None))
    }
}
