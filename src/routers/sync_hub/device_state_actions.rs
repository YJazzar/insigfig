use chrono::{DateTime, FixedOffset};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, QueryFilter,
};
use uuid::Uuid;

use crate::{
    old_schema::{self},
    utils::insigerror::InSigError,
};

use super::client_types;

pub async fn get_device_state(
    db: &DatabaseConnection,
    user_id: &String,
    state: &client_types::ClientDeviceSyncState,
) -> Result<old_schema::device_sync_state::Model, InSigError> {
    let mut fetched_state: Option<old_schema::device_sync_state::Model> = None;

    // Try to fetch using a server device ID and a client device ID
    if let Some(server_device_id) = state.server_device_id {
        fetched_state = old_schema::device_sync_state::Entity::find()
            .filter(old_schema::device_sync_state::Column::ClientDeviceId.eq(state.client_device_id))
            .filter(old_schema::device_sync_state::Column::ServerDeviceId.eq(server_device_id))
            .filter(old_schema::device_sync_state::Column::UserId.eq(user_id))
            .one(db)
            .await
            .map_err(InSigError::map_db_err("Failed to fetch device state"))?;
    }

    // If no record found, or if there was no server device ID specified, try to query without a server device ID
    if fetched_state.is_none() {
        fetched_state = old_schema::device_sync_state::Entity::find()
            .filter(old_schema::device_sync_state::Column::ClientDeviceId.eq(state.client_device_id))
            .filter(old_schema::device_sync_state::Column::UserId.eq(user_id))
            .one(db)
            .await
            .map_err(InSigError::map_db_err("Failed to fetch device state"))?;
    }

    // If we found a matching record and return it
    if let Some(fetched_state) = fetched_state {
        // Before returning it, check if the client has specified a last_synced_at time. If so, save that (the client could have lost
        // its data for all we know)
        if let Some(last_synced_at) = state.last_synced_at {
            let mut updated_record: old_schema::device_sync_state::ActiveModel = fetched_state.into();
            updated_record.last_synced_at = ActiveValue::Set(Some(last_synced_at));
            let updated_record = updated_record.update(db).await.map_err(InSigError::map_db_err("Could not update device sync state's last_synced_at column to match what the client is claiming it to be"))?;
            return Ok(updated_record);
        } else {
            return Ok(fetched_state);
        }
    }

    // Otherwise, create a new device state record
    let new_state = old_schema::device_sync_state::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_owned()),
        server_device_id: ActiveValue::Set(Uuid::new_v4()),
        client_device_id: ActiveValue::Set(state.client_device_id),
        last_synced_at: ActiveValue::NotSet, // TODO: figure out updating the time stamp
        created_at: ActiveValue::Set(chrono::Utc::now().into()),
    };

    let inserted_state = new_state
        .insert(db)
        .await
        .map_err(InSigError::map_db_err("Failed to insert new device state"))?;

    Ok(inserted_state)
}

pub async fn update_device_state(
    db: &DatabaseConnection,
    prev_state: old_schema::device_sync_state::Model,
    using_last_synced_at: Option<DateTime<FixedOffset>>,
) -> Result<old_schema::device_sync_state::Model, InSigError> {
    let mut updated_state: old_schema::device_sync_state::ActiveModel = prev_state.into();

    if using_last_synced_at.is_some() {
        updated_state.last_synced_at = ActiveValue::Set(using_last_synced_at);
    } else {
        updated_state.last_synced_at = ActiveValue::Set(Some(chrono::Utc::now().into()));
    }

    let updated_state = updated_state
        .update(db)
        .await
        .map_err(InSigError::map_db_err("Failed to update device state"))?;
    Ok(updated_state)
}
