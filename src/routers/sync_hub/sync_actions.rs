use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::DatabaseConnection;

use crate::{
    routers::sync_hub::{category_actions, device_state_actions, recipe_actions},
    old_schema::{self},
    utils::insigerror::InSigError,
};

use super::{client_types, response_types, sync_types::SyncRecordParams};

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<response_types::SyncPacketReply, Box<InSigError>> {
    let device_state =
        device_state_actions::get_device_state(db, &user_id, &sync_packet.device_sync_state)
            .await?;

    // Array of all the updated sync tokens to insert
    let mut params = SyncRecordParams {
        user_id,
        device_id: device_state.id,
        db,
        record_ref_map: HashMap::new(),
    };

    // Create the struct to hold the response payload
    let mut reply = response_types::SyncPacketReply {
        device_sync_state: device_state.into(),
        sync_tokens: Vec::new(),
        perf: None,
    };

    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        let new_sync_token =
            category_actions::process_category_delta(&params, category_delta).await?;
        insert_into_map(&mut params, &category_delta.sync_token, &new_sync_token);
        reply
            .sync_tokens
            .push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                category_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        let new_sync_token = recipe_actions::process_recipe_delta(&params, recipe_delta).await?;
        insert_into_map(&mut params, &recipe_delta.sync_token, &new_sync_token);
        reply
            .sync_tokens
            .push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                recipe_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // reply.perf = Some(ResponseTypes::TimedResponse {
    //     recipe_duration: recipe_duration,
    //     category_duration: category_duration,
    //     device_duration: device_duration,
    // });

    Ok(reply)
}

fn insert_into_map(
    params: &mut SyncRecordParams,
    client_token: &client_types::ClientSyncToken,
    token: &old_schema::sync_token::Model,
) {
    if let Some(transient_id) = &client_token.id.transient_id {
        params
            .record_ref_map
            .insert(transient_id.to_owned(), token.token_id);
    }
}
