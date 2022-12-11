use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use serde_json::Value;

use crate::{
    authentication::authenticator,
    blob_server::BlobServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess}, file_server::FileServer,
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_image);
}

#[post("photos/upload_image")]
async fn upload_image(
    req: HttpRequest,
    body: web::Payload,
    // blob: Data<BlobServer>,
) -> Result<InSigSuccess, InSigError> {
    println!("Headers: {:#?}", req.headers());

    let t = req.headers().get("metadata").ok_or_else(|| InSigError::from_str("No metadata header found"))?;
    let t = std::str::from_utf8( t.as_bytes()).or_else(|err| Err(InSigError::from_err(Box::new(err))))?;
    println!("String: {}", t);
    let t = format!("{}",t);
    let v: Value = serde_json::from_str(&t).or_else(|err| Err(InSigError::from_err(Box::new(err))))?;
    println!("metadata {:#?}", v);

    // println!("Bytes from request: {:#?}", body);
    // let user = authenticator::get_user(req)
    //     .await
    //     .ok_or_else(|| InSigError::from_str("No user attached"))?;

    // TODO: Figure out how to back it up to s3 (or if it's even necessary)
    // blob.upload_blob(&user.get_id(), body).await?;

    let image_name = req.headers().get("suggested_name").ok_or_else(|| InSigError::from_str("No name found"))?;
    let image_name = image_name.to_str().or_else(|err| Err(InSigError::from_err(Box::new(err))))?;
    FileServer::store_photo(&String::from("no_user"), body, &String::from(image_name)).await?;
    // FileServer::store_photo(&user.get_id(), body).await?;


    return Ok(InSigSuccess::new(format!("Good job")));
}
