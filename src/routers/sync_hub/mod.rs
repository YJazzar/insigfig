mod asset_actions;
mod category_actions;
pub mod client_types;
mod device_state_actions;
mod money_trx_actions;
mod recipe_actions;
pub mod response_types;
mod sync_actions;
mod sync_token_actions;
pub mod sync_types;

use actix_files::NamedFile;
use std::collections::HashMap;

use crate::authentication::authenticator;
use crate::core::config::ApplicationConfig;
use crate::routers::sync_hub::client_types::SyncAssetPacket;
use crate::routers::sync_hub::sync_types::SyncRecordParams;
use crate::utils::db_utils;
use crate::utils::insigerror::InSigError;
use crate::utils::insigsuccess::InSigSuccess;
use crate::utils::multipart_parser::MultipartParser;
use crate::utils::InSigResponseType;

use actix_web::web::JsonBody::Body;
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest, HttpResponse,
};
use sqlx::PgPool;

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(register_device);
    configurator.service(upload_sync_packet);
    configurator.service(request_device_updates);
    configurator.service(upload_asset);
    configurator.service(download_asset);
}

/// Entry point for client requests for getting a server device id
#[post("sync_hub/register_device")]
async fn register_device(
    req: HttpRequest,
    client_device_state: web::Json<client_types::ClientDeviceSyncState>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> InSigResponseType<client_types::ClientDeviceSyncState> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    let mut trx = db_utils::start_new_transaction(&db).await?;

    // Get the device sync state or insert it
    let result =
        device_state_actions::get_device_state(&mut trx, &user_id, &client_device_state).await;

    match result {
        Ok(_) => db_utils::commit_transaction(trx).await?,
        Err(_) => db_utils::rollback_transaction(trx).await?,
    };

    println!("{}", serde_json::to_string_pretty(&result).unwrap());
    dbg!(&result);

    Ok(InSigSuccess::new(result?.into()))
}

/// Entry point for client requests that want to send updates to the server
#[post("sync_hub/upload/sync_packet")]
async fn upload_sync_packet(
    req: HttpRequest,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> InSigResponseType<response_types::SyncPacketReply> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    let sync_packet_clone = sync_packet.clone();

    let mut trx = db_utils::start_new_transaction(&db).await?;
    let result = sync_actions::sync_records(user_id, sync_packet, &mut trx).await;
    match result {
        Ok(_) => db_utils::commit_transaction(trx).await?,
        Err(_) => db_utils::rollback_transaction(trx).await?,
    };

    println!("{}", serde_json::to_string_pretty(&result).unwrap());
    dbg!(sync_packet_clone);

    Ok(InSigSuccess::new(result?))
}

/// Entry point for client requests that want to download any data they don't have from the server
#[post("sync_hub/download/device_updates")]
async fn request_device_updates<'a>(
    req: HttpRequest,
    download_request: web::Json<client_types::ClientSyncDownloadRequest>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> InSigResponseType<client_types::SyncPacket> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?,
    };

    let mut trx = db_utils::start_new_transaction(&db).await?;

    let result = device_state_actions::get_device_updates(
        user_id,
        &mut trx,
        &download_request.device_sync_state,
    )
    .await;
    match result {
        Ok(_) => db_utils::commit_transaction(trx).await?,
        Err(_) => db_utils::rollback_transaction(trx).await?,
    }

    return result;
}

#[post("sync_hub/upload/asset_packet")]
pub async fn upload_asset(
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
            InSigError::build("Something went wrong while parsing metadata into a struct")
                .msg(format!("{err:#?}"))
        })?;

    tracing::debug!("Validated that the metadata was sent in the correct format");
    tracing::debug!("Parsed sync_asset_packet: {:#?}", &sync_asset_packet);

    let asset_delta = sync_asset_packet.asset;
    let device_sync_state = sync_asset_packet.device_sync_state;

    // Next get the actual asset raw data field
    let asset_data_field = &parsed_data[1];

    let mut trx = db_utils::start_new_transaction(&db).await?;
    let device_state =
        device_state_actions::get_device_state(&mut trx, &user_id, &device_sync_state).await?;

    // Array of all the updated sync tokens to insert
    let mut params = SyncRecordParams {
        user_id,
        device_id: device_state.id,
        db: &mut trx,
        transient_id_map: HashMap::new(),
    };

    let result = asset_actions::process_asset_delta(
        &mut params,
        &device_state,
        asset_delta,
        asset_data_field,
    )
    .await;

    match result {
        Ok(_) => db_utils::commit_transaction(trx).await?,
        Err(_) => db_utils::rollback_transaction(trx).await?,
    };

    tracing::debug!("Confirmed an asset field is defined");
    if asset_data_field.name != "asset" {
        return Err(InSigError::simple(
            "Expected the second part of the multipart packet to be named 'asset'.",
            "Are you sure the request packet is formatted correctly?",
        ));
    }

    tracing::debug!("Finished processing asset and returning");
    Ok(InSigSuccess::new(response_types::SyncPacketReply {
        device_sync_state,
        sync_tokens: vec![result?],
        perf: None,
    }))
}

#[post("sync_hub/download/asset_packet")]
pub async fn download_asset(
    req: HttpRequest,
    requested_asset: web::Json<client_types::SyncAssetPacket>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> Result<NamedFile, InSigError> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    tracing::debug!("received a request to download an asset");

    let mut trx = db_utils::start_new_transaction(&db).await?;
    let device_state = device_state_actions::get_device_state(
        &mut trx,
        &user_id,
        &requested_asset.device_sync_state,
    )
    .await?;

    // Array of all the updated sync tokens to insert
    let mut params = SyncRecordParams {
        user_id,
        device_id: device_state.id,
        db: &mut trx,
        transient_id_map: HashMap::new(),
    };

    let result = asset_actions::get_asset_path(&mut params, &requested_asset.asset).await;

    match result {
        Ok(_) => db_utils::commit_transaction(trx).await?,
        Err(_) => db_utils::rollback_transaction(trx).await?,
    };

    let asset_path = result?;

    Ok(NamedFile::open(&asset_path).map_err(|error| {
        InSigError::build("Could not server a static file ")
            .msg(format!("Check for any name conflicts and try again, or debug. File path tried to read from: {:#?}", asset_path))
            .error_obj(error.into())
    })?)
}
