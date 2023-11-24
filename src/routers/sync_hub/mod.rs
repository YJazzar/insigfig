mod category_actions;
pub mod client_types;
mod device_state_actions;
mod recipe_actions;
pub mod response_types;
mod sync_actions;
mod sync_token_actions;
mod sync_types;

use crate::{
    authentication::authenticator,
    core::config::ApplicationConfig,
    routers::sync_hub::sync_types::{SyncPacketCache, UpdatedRecordRequestParams},
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess, InSigResponseType},
};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sqlx::{PgConnection, PgPool, Postgres, Transaction};

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_sync_packet);
    configurator.service(request_device_updates);
}

async fn start_new_transaction(
    db: &Data<PgPool>,
) -> Result<Transaction<'static, Postgres>, InSigError> {
    let transaction = db.begin().await.map_err(InSigError::map_db_err(
        "Couldn't start a database transaction",
        None,
    ));
    tracing::debug!("Starting a database transaction");

    return transaction;
}

async fn rollback_transaction(trx: Transaction<'static, Postgres>) -> Result<(), InSigError> {
    trx.rollback().await.map_err(InSigError::map_db_err(
        "Couldn't rollback a database transaction",
        None,
    ))?;

    tracing::debug!("Rolled back the database transaction");

    Ok(())
}

async fn commit_transaction(trx: Transaction<'static, Postgres>) -> Result<(), InSigError> {
    trx.commit().await.map_err(InSigError::map_db_err(
        "Couldn't commit a database transaction",
        None,
    ))?;
    tracing::debug!("Committed the database transaction");
    Ok(())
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

    let mut trx = start_new_transaction(&db).await?;
    let result = sync_actions::sync_records(user_id, sync_packet, &mut *trx).await;
    match result {
        Ok(_) => commit_transaction(trx).await?,
        Err(_) => rollback_transaction(trx).await?,
    };

    println!("{}", serde_json::to_string_pretty(&result).unwrap());
    dbg!(sync_packet_clone);

    Ok(InSigSuccess::new(result?))
}

/// Entry point for client requests that want to download any data they don't have from the server
#[post("sync_hub/download/device_updates")]
async fn request_device_updates<'a>(
    req: HttpRequest,
    device_state: web::Json<client_types::ClientDeviceSyncState>,
    db: Data<PgPool>,
    config: Data<ApplicationConfig>,
) -> InSigResponseType<client_types::SyncPacket> {
    let user_id = match authenticator::get_user(&req, config).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?,
    };

    let mut trx = start_new_transaction(&db).await?;
    let result = get_device_updates(user_id, &mut trx, &device_state).await;

    return result;
}

async fn get_device_updates(
    user_id: String,
    trx: &mut PgConnection,
    device_state: &client_types::ClientDeviceSyncState,
) -> InSigResponseType<client_types::SyncPacket> {
    // Get the device state, which will dictate what records we'll need to fetch for this request
    let old_device_state =
        device_state_actions::get_device_state(&mut *trx, &user_id, &device_state).await?;

    // Create the sync packet cache, and start fetching all relevant records
    let mut params = UpdatedRecordRequestParams {
        db: &mut *trx,
        user_id,
        device_state: old_device_state,
        response_cache: SyncPacketCache::new(),
    };
    recipe_actions::get_updated_recipes(&mut params).await?;
    category_actions::get_updated_categories(&mut params).await?;

    // Update the device state's last synced at time
    let updated_device_state =
        device_state_actions::update_device_state(params.db, params.device_state, None).await?;

    // Convert the sync packet cache to the actual sync packet structure and return it
    let sync_packet = params
        .response_cache
        .convert_to_packet(updated_device_state);

    Ok(InSigSuccess::new(sync_packet))
}
