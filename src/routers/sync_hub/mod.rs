use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::DatabaseConnection;

use crate::{
    authentication::authenticator,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

mod sync_actions;
mod sync_types;
// mod recipe_actions;

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(sync_recipe);
}

#[post("sync_hub/sync_recipe")]
async fn sync_recipe(
    req: HttpRequest,
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess<sync_types::SyncPacketReply>, Box<InSigError>> {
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
