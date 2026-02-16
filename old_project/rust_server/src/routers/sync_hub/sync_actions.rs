use std::collections::HashMap;

use actix_web::web::{self};
use sqlx::PgConnection;

use crate::{
    routers::sync_hub::{category_actions, device_state_actions, recipe_actions},
    schema::sync_token::SyncToken,
    utils::insigerror::InSigError,
};

use super::{client_types, money_trx_actions, response_types, sync_types::SyncRecordParams};

/// Sync all records, and return a success response
pub async fn sync_records<'a>(
    user_id: String,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: &mut PgConnection,
) -> Result<response_types::SyncPacketReply, InSigError> {
    let device_state =
        device_state_actions::get_device_state(db, &user_id, &sync_packet.device_sync_state)
            .await?;

    // Array of all the updated sync tokens to insert
    let mut params = SyncRecordParams {
        user_id,
        device_id: device_state.id,
        db,
        transient_id_map: HashMap::new(),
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
            category_actions::process_category_delta(&mut params, category_delta).await?;

        // Add any transient IDs to the params struct
        track_transient_id(&mut params, &category_delta.sync_token, &new_sync_token);

        // Add the new/updated SyncToken to the response
        reply
            .sync_tokens
            .push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                category_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        let new_sync_token =
            recipe_actions::process_recipe_delta(&mut params, recipe_delta).await?;

        // Add any transient IDs to the params struct
        track_transient_id(&mut params, &recipe_delta.sync_token, &new_sync_token);

        // Add the SyncToken to the reply
        reply
            .sync_tokens
            .push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                recipe_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // add/update category records based on the category deltas
    for trx_delta in sync_packet.money_trx_deltas.iter() {
        let new_sync_token =
            money_trx_actions::process_money_trx_delta(&mut params, trx_delta).await?;

        // Add any transient IDs to the params struct
        track_transient_id(&mut params, &trx_delta.sync_token, &new_sync_token);

        // Add the new/updated SyncToken to the response
        reply
            .sync_tokens
            .push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                trx_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // reply.perf = Some(ResponseTypes::TimedResponse {
    //     recipe_duration: recipe_duration,
    //     category_duration: category_duration,
    //     device_duration: device_duration,
    // });

    Ok(reply)
}

/// When a new SyncToken is inserted, we expect a transient_id to have been passed by the client
/// Since new tokens wont have a server_id associated with them from the client, the transient ID
/// is used to create a linkage between records (so for example if an un-synced record references another
/// un-synced record, then this transient ID map will help the server figure out what record the client was
/// trying to reference)
fn track_transient_id(
    params: &mut SyncRecordParams,
    client_token: &client_types::ClientSyncToken,
    token: &SyncToken,
) {
    if let Some(transient_id) = &client_token.id.transient_id {
        params
            .transient_id_map
            .insert(transient_id.to_owned(), token.token_id);
    }
}
