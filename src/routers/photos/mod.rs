use crate::schema::tnydrm_asset::TnydrmAsset;
use crate::{core::config::ApplicationConfig, utils::misc::get_packet_header};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use futures_util::StreamExt;
use sqlx::PgPool;

use crate::{
    authentication::authenticator,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_image);
    configurator.service(upload_image_multipart);
}

#[post("photos/upload_image")]
async fn upload_image(
    req: HttpRequest,
    body: web::Payload,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<TnydrmAsset>, InSigError> {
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

    // Insert the new record into that assets table
    let result = sqlx::query_as!(TnydrmAsset,
        "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;", 
        user_id, server_path, device_path, image_name, size
    ).fetch_one(db.as_ref()).await.map_err(|err| {
        InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
    })?;

    println!("{:#?}", result);

    Ok(InSigSuccess::new(result))
}

struct ImageMetadata {
    //T/he image name (ex: "IMG_7156.HEIC")
    pub image_name: String,
    /// The full image path as reported by the device (ex: "file:///var/mobile/Media/DCIM/107APPLE/IMG_7138.HEIC")
    pub device_path: String,
}

#[post("photos/upload_image_multipart")]
async fn upload_image_multipart(
    req: HttpRequest,
    mut payload: actix_multipart::Multipart,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<()>, InSigError> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };


    // iterate over multipart stream
    while let Some(item) = payload.next().await {
        let mut field = item.map_err(|err| {
            return InSigError::build("Something went wrong while parsing a multipart field")
                .msg(format!("{err:#?}"));
        })?;

        tracing::debug!("-- FIELD: {field:#?}");

        // Field in turn is stream of *Bytes* object
        while let Some(chunk) = field.next().await {
            let chunk = chunk.map_err(|err| {
                return InSigError::build("Something went wrong while parsing a multipart chunk")
                    .msg(format!("{err:#?}"));
            })?;
            tracing::debug!("-- CHUNK: {:?}", std::str::from_utf8(&chunk));
        }
    }

   
    tracing::debug!("FINISHED and returning");
    Ok(InSigSuccess::new(()))
}


// #[post("photos/upload_image_multipart")]
// async fn upload_image_multipart(
//     req: HttpRequest,
//     mut body: web::Payload,
//     db: Data<PgPool>,
//     config: Data<ApplicationConfig>,
// ) -> Result<InSigSuccess<()>, InSigError> {
//     let user_id = match authenticator::get_user(&req, config).await {
//         Ok(user) => user.get_id(),
//         Err(err) => Err(err)?, // String::from("no_user"),
//     };

    
//     while let Some(line) = body.next().await {
//         match line {
//             Ok(bytes) => {
//                 tracing::debug!("{bytes:#?}")
//             }
//             Err(error) => Err(
//                 InSigError::build("Error while reading file from HTTP packet")
//                     .error_obj(error.into()),
//             )?,
//         }
//     }
   
//     tracing::debug!("FINISHED and returning");
//     Ok(InSigSuccess::new(()))
// }
