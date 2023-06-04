mod category_actions;
mod client_types;
mod device_state_actions;
mod recipe_actions;
mod response_types;
mod sync_actions;
mod sync_token_actions;

use crate::{
    authentication::authenticator,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};
use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::DatabaseConnection;

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(upload_sync_packet);
    configurator.service(request_device_updates);
}

#[post("sync_hub/upload/sync_packet")]
async fn upload_sync_packet(
    req: HttpRequest,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess<response_types::SyncPacketReply>, Box<InSigError>> {
    let user_id = match authenticator::get_user(&req).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?, // String::from("no_user"),
    };

    let sync_packet_clone = sync_packet.clone();
    let result = sync_actions::sync_records(user_id, sync_packet, db.as_ref()).await?;
    let reply = InSigSuccess::new(result);
    println!("{}", serde_json::to_string_pretty(&reply).unwrap());
    dbg!(sync_packet_clone);
    Ok(reply)
}

#[post("sync_hub/download/device_updates")]
async fn request_device_updates(
    req: HttpRequest,
    device_state: web::Json<client_types::ClientDeviceSyncState>,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess<client_types::SyncPacket>, Box<InSigError>> {
    let user_id = match authenticator::get_user(&req).await {
        Ok(user) => user.get_id(),
        Err(err) => Err(err)?,
    };

    let server_device_state =
        device_state_actions::get_device_state(&db, &user_id, &device_state).await?;

    let deltas =
        device_state_actions::get_updated_recipes(&db, &server_device_state, &user_id).await;
    dbg!(&deltas);

    let ds: client_types::ClientDeviceSyncState = device_state.0;

    let sync_packet = client_types::SyncPacket {
        device_sync_state: ds, // TODO: send an actual updated device state
        category_deltas: Vec::new(),
        recipe_deltas: deltas?,
    };

    dbg!(sync_packet.clone());
    Ok(InSigSuccess::new(sync_packet))
}
