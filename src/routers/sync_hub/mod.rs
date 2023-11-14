mod category_actions;
mod client_types;
mod device_state_actions;
mod recipe_actions;
mod response_types;
mod sync_actions;
mod sync_token_actions;
mod sync_types;

use crate::{
    authentication::authenticator,
    core::config::ApplicationConfig,
    routers::sync_hub::sync_types::{SyncPacketCache, UpdatedRecordRequestParams},
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sqlx::PgPool;

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_sync_packet);
    configurator.service(request_device_updates);
}

/// Entry point for client requests that want to send updates to the server
#[post("sync_hub/upload/sync_packet")]
async fn upload_sync_packet(
    req: HttpRequest,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<response_types::SyncPacketReply>, Box<InSigError>> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    let sync_packet_clone = sync_packet.clone();

    // Sync all records, and return a success response
    let result = sync_actions::sync_records(user_id, sync_packet, db.as_ref()).await?;
    let reply = InSigSuccess::new(result);

    println!("{}", serde_json::to_string_pretty(&reply).unwrap());
    dbg!(sync_packet_clone);
    Ok(reply)
}

/// Entry point for client requests that want to download any data they don't have from the server
#[post("sync_hub/download/device_updates")]
async fn request_device_updates(
    req: HttpRequest,
    device_state: web::Json<client_types::ClientDeviceSyncState>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<client_types::SyncPacket>, Box<InSigError>> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?,
    };

    // Get the device state, which will dictate what records we'll need to fetch for this request
    let old_device_state =
        device_state_actions::get_device_state(&db, &user_id, &device_state).await?;

    // Create the sync packet cache, and start fetching all relevant records
    let mut params = UpdatedRecordRequestParams {
        db: &db,
        user_id,
        device_state: old_device_state,
        response_cache: SyncPacketCache::new(),
    };
    recipe_actions::get_updated_recipes(&mut params).await?;
    category_actions::get_updated_categories(&mut params).await?;

    // Update the device state's last synced at time
    let updated_device_state =
        device_state_actions::update_device_state(&db, params.device_state, None).await?;

    // Convert the sync packet cache to the actual sync packet structure and return it
    let sync_packet = params
        .response_cache
        .convert_to_packet(updated_device_state);
    Ok(InSigSuccess::new(sync_packet))
}
