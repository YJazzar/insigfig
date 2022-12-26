use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::{ActiveValue, DatabaseConnection};

use crate::schema::asset;
use sea_orm::prelude::*;

use crate::{
    authentication::authenticator,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_image);
}

#[post("photos/upload_image")]
async fn upload_image(
    req: HttpRequest,
    body: web::Payload,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess, InSigError> {
    let user_id = match authenticator::get_user(&req).await {
        Ok(user) => user.get_id(),
        Err(_) => String::from("no_user"),
    };

    println!("Headers: {:#?}", req.headers());

    // Get the image name (ex: "IMG_7156.HEIC")
    let image_name = req.headers().get("image_name").ok_or_else(|| {
        InSigError::build(
            "No suggested image name found (expected to find it in the header 'image_name')",
        )
    })?;
    let image_name = image_name.to_str().or_else(|err| {
        Err(
            InSigError::build("Failed to convert image name to a valid string")
                .error_obj(err.into()),
        )
    })?;

     // Get the full image path as reported by the device (ex: "IMG_7156.HEIC")
     let device_path = req.headers().get("device_path").ok_or_else(|| {
        InSigError::build(
            "No suggested image name found (expected to find it in the header 'image_name')",
        )
    })?;
    let device_path = device_path.to_str().or_else(|err| {
        Err(
            InSigError::build("Failed to convert image name to a valid string")
                .error_obj(err.into()),
        )
    })?;

    let (path, size) = FileServer::store_photo(&user_id, body, &String::from(image_name)).await?;
    let size: i64 = size.try_into().or_else(|_| {
        Err(InSigError::build(
            "Image size is too large. (Couldn't safely cast a u64 -> i64).",
        ))
    })?;

    let new_record = asset::ActiveModel {
        file_size: ActiveValue::Set(size),
        server_path: ActiveValue::Set(path),
        device_path: ActiveValue::Set(device_path.to_owned()),
        device_file_name: ActiveValue::Set(image_name.to_owned()),
        user_id: ActiveValue::Set(user_id),
        ..Default::default()
    };

    let t = new_record.insert(db.as_ref()).await.or_else(|err| {
        Err(InSigError::build("Failed to insert new photo into assets table").error_obj(err.into()))
    })?;

    return Ok(InSigSuccess::new(serde_json::to_string_pretty(&t).unwrap()));
}
