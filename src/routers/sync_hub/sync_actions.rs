use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::DatabaseConnection;
use uuid::Uuid;

use crate::{
    routers::sync_hub::{category_actions, device_state_actions, recipe_actions},
    schema::{self},
    utils::insigerror::InSigError,
};

use super::{client_types, response_types};

pub struct CommonParams<'a> {
    pub user_id: String,
    pub device_id: i32,
    pub db: &'a DatabaseConnection,
    pub record_ref_map: HashMap<String, Uuid>,
}

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<response_types::SyncPacketReply, Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    // TODO: figure this stuff out too
    // let device_state =
    //     get_or_create_device_sync_state(&user_id, db, &sync_packet.device_sync_state).await?;

    let device_state =
        device_state_actions::get_device_state(db, &user_id, &sync_packet.device_sync_state)
            .await?;

    // Array of all the updated sync tokens to insert
    let mut params = CommonParams {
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
    params: &mut CommonParams,
    client_token: &client_types::ClientSyncToken,
    token: &schema::sync_token::Model,
) {
    if let Some(transient_id) = &client_token.id.transient_id {
        params
            .record_ref_map
            .insert(transient_id.to_owned(), token.token_id);
    }
}
