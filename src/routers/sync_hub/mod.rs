use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::DatabaseConnection;

use crate::{
    routers::sync_hub::{sync_types::RecipeRecord},
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

mod sync_actions;
mod sync_types;

pub fn sync_hub_router(configurator: &mut web::ServiceConfig) {
    configurator.service(sync_recipe);
}

#[post("sync_hub/sync_recipe")]
async fn sync_recipe(
    req: HttpRequest,
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess, InSigError> {
    // let user_id = match authenticator::get_user(&req).await {
    //     Ok(user) => user.get_id(),
    //     Err(err) => Err(err)?, // String::from("no_user"),
    // };

    sync_actions::sync_records(sync_packet);

    Ok(InSigSuccess::new(
        serde_json::to_string_pretty("{}").unwrap(),
    ))
}
