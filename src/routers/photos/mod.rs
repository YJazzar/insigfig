use actix_web::{
    post,
    web::{self},
    HttpRequest,
};
use serde_json::Value;

use crate::{
    authentication::authenticator,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_image);
}

#[post("photos/upload_image")]
async fn upload_image(req: HttpRequest, body: web::Payload) -> Result<InSigSuccess, InSigError> {
    println!("Headers: {:#?}", req.headers());

    let t = req
        .headers()
        .get("metadata")
        .ok_or_else(|| InSigError::build("No metadata header found"))?;
    let t = std::str::from_utf8(t.as_bytes())
        .or_else(|err| {
            Err(InSigError::build("Failed to convert metadata to a string")
                .error_obj(Box::new(err)))
        })?
        .to_string();

    let v: Value = serde_json::from_str(&t).or_else(|err| {
        Err(
            InSigError::build("Failed to convert metadata into a json structure")
                .error_obj(Box::new(err)),
        )
    })?;
    println!("metadata {:#?}", v);

    let user_id = match authenticator::get_user(&req).await {
        Ok(user) => user.get_id(),
        Err(_) => String::from("no_user"),
    };

    let image_name = req
        .headers()
        .get("suggested_name")
        .ok_or_else(|| InSigError::build("No suggested image name found"))?;
    let image_name = image_name.to_str().or_else(|err| {
        Err(
            InSigError::build("Failed to convert image name to a valid string")
                .error_obj(Box::new(err)),
        )
    })?;
    FileServer::store_photo(&user_id, body, &String::from(image_name)).await?;

    return Ok(InSigSuccess::new(format!("Good job")));
}
