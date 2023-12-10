use crate::routers::sync_hub::client_types::{self, SyncAssetPacket};
use crate::routers::sync_hub::response_types;
use crate::schema::tnydrm_asset::TnydrmAsset;
use crate::utils::InSigResponseType;
use crate::{core::config::ApplicationConfig, utils::multipart_parser::MultipartParser};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sqlx::PgPool;

use crate::{
    authentication::authenticator,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn photos_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_asset);
}

#[post("photos/upload_asset")]
async fn upload_asset(
    req: HttpRequest,
    payload: actix_multipart::Multipart,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> InSigResponseType<response_types::SyncPacketReply> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    tracing::debug!("received a request to photos/upload_image");

    let parsed_data = MultipartParser::parse_packet(payload).await?;

    // First get the asset's metadata
    let metadata_field = &parsed_data[0];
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

    let asset_delta = sync_asset_packet.asset;
    let device_sync_state = sync_asset_packet.device_sync_state;

    // Next get the actual asset raw data field
    let asset_data_field = &parsed_data[1];

    tracing::debug!("Confirmed an asset field is defined");
    if asset_data_field.name != "asset" {
        return Err(InSigError::simple(
            "Expected the second part of the multipart packet to be named 'asset'.",
            "Are you sure the request packet is formatted correctly?",
        ));
    }

    // Simple check to see if an image with that name already exists or not
    // let client_image_path = &asset_delta.file_name.to_owned();
    // let client_image_path = url::Url::parse(client_image_path).map_err(|err| {
    //     return InSigError::build(
    //         "Something went wrong while converting the local_file_url into an actual URL",
    //     )
    //     .error_obj(err.into());
    // })?;
    // tracing::debug!("path segments: {:#?}", client_image_path.path_segments());
    // let file_name = client_image_path
    //     .path_segments()
    //     .expect("The file URL for the client path was not formatted properly")
    //     .into_iter()
    //     .last()
    //     .expect("A file name should be present in the device's passed url");
    if FileServer::check_asset_exists(
        &user_id,
        &asset_delta.asset_descriptor,
        &asset_delta.file_name.to_owned(),
    ) {
        tracing::error!("An asset already exists");
        Err(InSigError::simple(
            "A duplicate upload was detected.",
            format!(
                "The image '{}' already exists on the server. Are you uploading a duplicate image?",
                asset_delta.file_name
            ),
        ))?
    }
    // Download the asset, then retrieve the server path and the asset's size in bytes
    let (server_path, size) = FileServer::store_photo(
        &user_id,
        &asset_delta.asset_descriptor,
        &asset_data_field.bytes,
        &asset_delta.file_name,
    )
    .await?;
    let size: i64 = size.try_into().map_err(|_| {
        InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
    })?;

    tracing::debug!("Finished file download. Got a size of {size}");

    // Insert the new record into that assets table
    // TODO: insert the values
    let result = sqlx::query_as!(TnydrmAsset,
        "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;", 
        user_id, server_path, asset_delta.file_name.to_string(), asset_delta.file_name.to_string(), size
    ).fetch_one(db.as_ref()).await.map_err(|err| {
        InSigError::build("Failed to insert new photo into assets table").error_obj(err.into())
    })?;

    tracing::debug!("FINISHED and returning");

    Ok(InSigSuccess::new(response_types::SyncPacketReply {
        device_sync_state: device_sync_state,
        sync_tokens: vec![], // TODO: send sync token back
        perf: None,
    }))
}
