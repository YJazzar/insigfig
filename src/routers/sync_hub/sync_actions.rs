use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{
    routers::sync_hub::{category_actions, recipe_actions},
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

    let mut device_state = get_device_state(&user_id, db, &sync_packet.device_sync_state).await?;
    if device_state.is_none() {
        device_state = Some(
            get_or_create_device_sync_state(&user_id, db, &sync_packet.device_sync_state).await?,
        );
    }
    let device_state = device_state.unwrap();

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

async fn get_or_create_device_sync_state(
    user_id: &String,
    db: &DatabaseConnection,
    device_sync_state: &client_types::ClientDeviceSyncState,
) -> Result<schema::device_sync_state::Model, InSigError> {
    let fetched_device_state = get_device_state(user_id, db, device_sync_state).await?;

    if let Some(fetched_device_state) = fetched_device_state {
        return Ok(fetched_device_state);
    }

    // If we reached this point, then we can assume that we could not find the correct device sync state record and we should instead create our own
    let new_device = create_device_sync_state_from_client(user_id, device_sync_state);
    new_device.insert(db).await.map_err(|err| {
        InSigError::build("Failed to insert device sync state into DeviceSyncState table")
            .error_obj(err.into())
    })
}

/// Returns the device state record
async fn get_device_state(
    user_id: &String,
    db: &DatabaseConnection,
    device_state: &client_types::ClientDeviceSyncState,
) -> Result<Option<schema::device_sync_state::Model>, InSigError> {
    // If there is a server ID defined, then use it in the query
    if let Some(server_device_id) = device_state.server_device_id {
        if let Some(device_sync_state) = schema::device_sync_state::Entity::find()
            .filter(schema::device_sync_state::Column::ServerDeviceId.eq(server_device_id))
            .filter(schema::device_sync_state::Column::UserId.eq(user_id.to_owned()))
            .one(db)
            .await
            .map_err(|err| {
                InSigError::build(
                    "Failed to fetch a device sync state record based on the client and server IDs",
                )
                .error_obj(err.into())
            })?
        {
            return Ok(Some(device_sync_state));
        }
    }

    // Otherwise, return None so that the callee can create a new device records
    Ok(None)
}

fn create_device_sync_state_from_client(
    user_id: &String,
    device_sync_state: &client_types::ClientDeviceSyncState,
) -> schema::device_sync_state::ActiveModel {
    schema::device_sync_state::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_string()),
        server_device_id: ActiveValue::Set(Uuid::new_v4()),
        client_device_id: ActiveValue::Set(device_sync_state.client_device_id),
        last_synced_at: ActiveValue::Set(None),
        created_at: ActiveValue::Set(chrono::Utc::now().into()),
    }
}
