use crate::routers::sync_hub::client_types::SyncAssetPacket;
use crate::schema::tnydrm_asset::TnydrmAsset;
use crate::{core::config::ApplicationConfig, utils::misc::get_packet_header};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use futures_util::StreamExt;
use sqlx::PgPool;
use std::os::unix::ffi::OsStrExt;

use crate::{
    authentication::authenticator,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    // configurator.service(upload_image);
    configurator.service(upload_image_multipart);
    configurator.service(upload_image_multipart2);
}

// #[post("photos/upload_image_old")]
// async fn upload_image(
//     req: HttpRequest,
//     body: web::Payload,
//     db: Data<PgPool>,
//     config: Data<ApplicationConfig>,
// ) -> Result<InSigSuccess<TnydrmAsset>, InSigError> {
//     let user_id = match authenticator::get_user(&req, config).await {
//         Ok(user) => user.get_id(),
//         Err(err) => Err(err)?, // String::from("no_user"),
//     };

//     println!("Headers: {:#?}", req.headers());

//     // Get the image name (ex: "IMG_7156.HEIC")
//     let image_name = get_packet_header(&req, "image_name")?;
//     // Get the full image path as reported by the device (ex: "file:///var/mobile/Media/DCIM/107APPLE/IMG_7138.HEIC")
//     let device_path = get_packet_header(&req, "device_path")?;

//     // Simple check to see if an image with that name already exists or not
//     if FileServer::check_asset_exists(&user_id, &image_name.to_owned()) {
//         Err(InSigError::simple(
//             "A duplicate upload was detected.",
//             format!(
//                 "The image '{}' already exists on the server. Are you uploading a duplicate image?",
//                 image_name
//             ),
//         ))?
//     }

//     // Download the asset, then retrieve the server path and the asset's size in bytes
//     let (server_path, size) = FileServer::store_photo(&user_id, body, image_name).await?;
//     let size: i64 = size.try_into().map_err(|_| {
//         InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
//     })?;

//     // Insert the new record into that assets table
//     let result = sqlx::query_as!(TnydrmAsset,
//         "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
//         VALUES ($1, $2, $3, $4, $5)
//         RETURNING *;",
//         user_id, server_path, device_path, image_name, size
//     ).fetch_one(db.as_ref()).await.map_err(|err| {
//         InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
//     })?;

//     println!("{:#?}", result);

//     Ok(InSigSuccess::new(result))
// }

// #[post("photos/upload_image")]
// async fn upload_image_multipart(
//     req: HttpRequest,
//     mut payload: actix_multipart::Multipart,
//     db: Data<PgPool>,
//     config: Data<ApplicationConfig>,
// ) -> Result<InSigSuccess<()>, InSigError> {
//     let user_id = match authenticator::get_user(&req, config).await {
//         Ok(user) => user.get_id(),
//         Err(err) => Err(err)?, // String::from("no_user"),
//     };

//     tracing::debug!("received a request to photos/upload_image");

//     // First get the asset's metadata
//     let metadata_field = payload.next().await;
//     tracing::debug!("FIELD metadata_field: {metadata_field:#?}");
//     let mut metadata_field = metadata_field.map_or_else(
//         || {
//             // evaluates when metadata_field == None()
//             return Err(InSigError::simple(
//                 "Expected a multipart formatted packet, but failed to extract the metadata body (first field)",
//                 "Are you sure the request packet is formatted correctly?",
//             ));
//         },
//         |item| {
//             // evaluates when metadata_field == Some()
//             item.map_err(|err| {
//                 return InSigError::build(
//                     "Something went wrong while parsing first portion of the multipart packet.",
//                 )
//                 .msg(format!("{err:#?}"));
//             })
//         },
//     )?;

//     if metadata_field.name() != "metadata" {
//         return Err(InSigError::simple(
//             "Expected the first part of the multipart packet to be named 'metadata'.",
//             "Are you sure the request packet is formatted correctly?",
//         ));
//     }

//     let mut metadata_bytes: Vec<u8> = Vec::new();

//     // Field in turn is stream of *Bytes* object
//     while let Some(chunk) = metadata_field.next().await {
//         let chunk = chunk.map_err(|err| {
//             InSigError::build("Something went wrong while parsing a multipart chunk")
//                 .msg(format!("{err:#?}"))
//         })?;
//         metadata_bytes.extend_from_slice(&chunk.as_ref());
//     }

//     let sync_asset_packet: SyncAssetPacket =
//         serde_json::from_slice(&metadata_bytes).map_err(|err| {
//             InSigError::build("Something went wrong while parsing metadata into struct")
//                 .msg(format!("{err:#?}"))
//         })?;

//     tracing::debug!("Validated metadata and extracted the right info");
//     dbg!(&sync_asset_packet);

//     // Next get the actual asset raw data field
//     let asset_data_field = payload.next().await;

//     tracing::debug!("Found some field for asset_data_field: {asset_data_field:#?}");
//     let asset_data_field = asset_data_field.map_or_else(
//         || {
//             tracing::debug!("asset_data_field turned out to be a None() type");
//             // evaluates when metadata_field == None()
//             return Err(InSigError::simple(
//                 "Expected a multipart formatted packet, but failed to extract the asset's raw data (second field)",
//                 "Are you sure the request packet is formatted correctly?",
//             ));
//         },
//         |item| {
//             tracing::debug!("asset_data_field turned out to be a Some() type");
//             // evaluates when metadata_field == Some()
//             item.map_err(|err| {

//                 tracing::debug!("asset_data_field turned out to be a Some(Err()) type");
//                 return InSigError::build(
//                     "Something went wrong while parsing first portion of the multipart packet.",
//                 )
//                 .error_obj_as_str(format!("{err:#?}"));
//             })
//         },
//     )?;

//     tracing::debug!("Confirmed an asset field is defined");
//     if asset_data_field.name() != "asset" {
//         return Err(InSigError::simple(
//             "Expected the second part of the multipart packet to be named 'asset'.",
//             "Are you sure the request packet is formatted correctly?",
//         ));
//     }

//     // Simple check to see if an image with that name already exists or not
//     let client_image_path = &sync_asset_packet.asset.local_file_url.to_owned();
//     if FileServer::check_asset_exists(&user_id, &client_image_path) {
//         tracing::error!("An asset already exists");
//         Err(InSigError::simple(
//             "A duplicate upload was detected.",
//             format!(
//                 "The image '{}' already exists on the server. Are you uploading a duplicate image?",
//                 sync_asset_packet.asset.local_file_url
//             ),
//         ))?
//     }

//     tracing::debug!("Starting to download file");
//     // Download the asset, then retrieve the server path and the asset's size in bytes
//     let (server_path, size) =
//         FileServer::store_photo(&user_id, asset_data_field, client_image_path).await?;
//     let size: i64 = size.try_into().map_err(|_| {
//         InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
//     })?;

//     tracing::debug!("Finished file download. Got a size of {size}");
//     let thinkg = payload.next().await;
//     tracing::debug!("last thinkg: {thinkg:#?}");

//     // Insert the new record into that assets table
//     // TODO: insert the values
//     let result = sqlx::query_as!(TnydrmAsset,
//         "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
//         VALUES ($1, $2, $3, $4, $5)
//         RETURNING *;",
//         user_id, server_path, client_image_path, client_image_path, size
//     ).fetch_one(db.as_ref()).await.map_err(|err| {
//         InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
//     })?;

//     tracing::debug!("FINISHED and returning");

//     dbg!(sync_asset_packet);
//     Ok(InSigSuccess::new(()))
// }

#[derive(Debug)]
struct PartOfThing {
    bytes: Vec<u8>,
    name: String,
}

#[post("photos/upload_image")]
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

    let mut things: Vec<PartOfThing> = Vec::new();

    // iterate over multipart stream
    while let Some(item) = payload.next().await {
        let mut field = item.map_err(|err| {
            return InSigError::build("Something went wrong while parsing a multipart field")
                .msg(format!("{err:#?}"));
        })?;

        let mut new_thing = PartOfThing {
            bytes: Vec::new(),
            name: field.name().to_owned(),
        };

        tracing::debug!("-- FIELD: {field:#?}");

        // Field in turn is stream of *Bytes* object
        while let Some(chunk) = field.next().await {
            let chunk = chunk.map_err(|err| {
                return InSigError::build("Something went wrong while parsing a multipart chunk")
                    .error_obj_as_str(format!("{err:#?}"));
            })?;

            new_thing.bytes.extend_from_slice(chunk.as_ref());
            tracing::debug!("-- CHUNK: {:?}", chunk.len());
        }

        things.push(new_thing);
    }

    tracing::debug!("received a request to photos/upload_image");

    // First get the asset's metadata
    let metadata_field = &things[0];
    if metadata_field.name != "metadata" {
        return Err(InSigError::simple(
            "Expected the first part of the multipart packet to be named 'metadata'.",
            "Are you sure the request packet is formatted correctly?",
        ));
    }

    let sync_asset_packet: SyncAssetPacket = serde_json::from_slice(&metadata_field.bytes)
        .map_err(|err| {
            InSigError::build("Something went wrong while parsing metadata into struct")
                .msg(format!("{err:#?}"))
        })?;

    tracing::debug!("Validated metadata and extracted the right info");
    dbg!(&sync_asset_packet);

    // Next get the actual asset raw data field
    let asset_data_field = &things[1];

    // tracing::debug!("Found some field for asset_data_field: {asset_data_field:#?}");

    tracing::debug!("Confirmed an asset field is defined");
    if asset_data_field.name != "asset" {
        return Err(InSigError::simple(
            "Expected the second part of the multipart packet to be named 'asset'.",
            "Are you sure the request packet is formatted correctly?",
        ));
    }

    // Simple check to see if an image with that name already exists or not
    let client_image_path = &sync_asset_packet.asset.local_file_url.to_owned();
    let client_image_path = url::Url::parse(client_image_path).map_err(|err| {
        return InSigError::build(
            "Something went wrong while converting the local_file_url into an actual URL",
        )
        .error_obj(err.into());
    })?;
    tracing::debug!("path segments: {:#?}", client_image_path.path_segments());
    let file_name = client_image_path
        .path_segments()
        .expect("The file URL for the client path was not formatted properly")
        .into_iter()
        .last()
        .expect("A file name should be present in the device's passed url");
    if FileServer::check_asset_exists(&user_id, &file_name.to_owned()) {
        tracing::error!("An asset already exists");
        Err(InSigError::simple(
            "A duplicate upload was detected.",
            format!(
                "The image '{}' already exists on the server. Are you uploading a duplicate image?",
                sync_asset_packet.asset.local_file_url
            ),
        ))?
    }

    tracing::debug!("Starting to download file");
    // Download the asset, then retrieve the server path and the asset's size in bytes
    let (server_path, size) =
        FileServer::store_photo(&user_id, &asset_data_field.bytes, &file_name).await?;
    let size: i64 = size.try_into().map_err(|_| {
        InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
    })?;

    tracing::debug!("Finished file download. Got a size of {size}");
    let thinkg = payload.next().await;
    tracing::debug!("last thinkg: {thinkg:#?}");

    // Insert the new record into that assets table
    // TODO: insert the values
    let result = sqlx::query_as!(TnydrmAsset,
        "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;", 
        user_id, server_path, client_image_path.to_string(), client_image_path.to_string(), size
    ).fetch_one(db.as_ref()).await.map_err(|err| {
        InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
    })?;

    tracing::debug!("FINISHED and returning");

    dbg!(sync_asset_packet);
    Ok(InSigSuccess::new(()))
}

#[post("photos/upload_images")]
async fn upload_image_multipart2(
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
