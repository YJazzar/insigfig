use actix_web::{
    http,
    web::{self},
};
use aws_sdk_s3::{Client, Config, Credentials, Endpoint, Region};
// use aws_smithy_http::body::{SdkBody, BoxBody};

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
            .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

        let bucket_location = result
            .location()
            .ok_or_else(|| InSigError::from_str("Could not create a user bucket"))?;

        Ok(String::from(bucket_location))
    }

    pub async fn upload_blob(
        &self,
        _user_id: &String,
        mut _payload: web::Payload,
    ) -> Result<(), InSigError> {
        // let rp = Arc::new(payload);

        // start: actix::web::Payload
        //
        // Finish (hopefully): aws_s3::SdkBody

        // let stream: dyn futures_util::Stream = payload.into_inner().into();

        // let body = hyper::Body::wrap_stream(rp);
        // // convert hyper::Body into SdkBody
        // let body = PayloadWrapper{ inner_payload: &mut payload };
        // let box_body = BoxBody::from(body.into());
        // let bpdy = SdkBody::from(payload.);
        // let byte_stream = ByteStream::new();

        // let bb: &[u8] = blob.borrow();
        // println!("Bytes1: {:?}", bb);
        // let frmt_bytes = Bytes::copy_from_slice(bb);
        // println!("Bytes2: {:?}", frmt_bytes);
        // let now = SystemTime::now();
        // let now: DateTime<Utc> = now.into();
        // let now = now.to_rfc3339();

        // let translated_blob = ByteStream::from(frmt_bytes);
        // println!("Bytes2: {:?}", translated_blob);
        // let t = self.minio_client
        //     .put_object()
        //     .body(translated_blob)
        //     .key(now)
        //     .bucket(user_id)
        //     .send()
        //     .await
        //     .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

        return Ok(());
    }
}

// struct PayloadWrapper<'a> {
//     pub inner_payload: &'a mut web::Payload
// }
// impl<'a> http_body::Body for PayloadWrapper<'a> {
//     type Data = actix_web::web::Bytes;

//     type Error = PayloadError;

//     // Attempt to pull out the next data buffer of this stream.
//     fn poll_data(
//         self: std::pin::Pin<&mut Self>,
//         cx: &mut std::task::Context<'_>,
//     ) -> std::task::Poll<Option<Result<Self::Data, Self::Error>>> {

//         let ip = self.get_mut().inner_payload.poll_next_unpin(cx);

//         // todo!()
//         return ip;
//     }

//     fn poll_trailers(
//         self: std::pin::Pin<&mut Self>,
//         cx: &mut std::task::Context<'_>,
//     ) -> std::task::Poll<Result<Option<reqwest::header::HeaderMap>, Self::Error>> {
//         todo!()
//     }
// }
