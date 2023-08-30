use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::{ActiveValue, DatabaseConnection};

use crate::{
    schema::{self, tnydrm_asset},
    utils::misc::get_packet_header, core::config::ApplicationConfig,
};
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
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<schema::tnydrm_asset::Model>, Box<InSigError>> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    println!("Headers: {:#?}", req.headers());

    // Get the image name (ex: "IMG_7156.HEIC")
    let image_name = get_packet_header(&req, "image_name")?;
    // Get the full image path as reported by the device (ex: "file:///var/mobile/Media/DCIM/107APPLE/IMG_7138.HEIC")
    let device_path = get_packet_header(&req, "device_path")?;

    // Simple check to see if an image with that name already exists or not
    if FileServer::check_asset_exists(&user_id, &image_name.to_owned()) {
        Err(InSigError::simple(
            "A duplicate upload was detected.",
            format!(
                "The image '{}' already exists on the server. Are you uploading a duplicate image?",
                image_name
            ),
        ))?
    }

    // Download the asset, then retrieve the server path and the asset's size in bytes
    let (server_path, size) = FileServer::store_photo(&user_id, body, image_name).await?;
    let size: i64 = size.try_into().map_err(|_| {
        InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
    })?;

    // Create the new asset record to store in the DB
    let new_record = tnydrm_asset::ActiveModel {
        file_size: ActiveValue::Set(size),
        server_path: ActiveValue::Set(server_path),
        device_path: ActiveValue::Set(device_path.to_owned()),
        device_file_name: ActiveValue::Set(image_name.to_owned()),
        user_id: ActiveValue::Set(user_id),
        ..Default::default()
    };

    // Insert the new record into that assets table
    let t = new_record.insert(db.as_ref()).await.map_err(|err| {
        InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
    })?;

    Ok(InSigSuccess::new(t))
}
