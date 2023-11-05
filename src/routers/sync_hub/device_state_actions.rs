use actix_web::dev;
use chrono::{DateTime, FixedOffset, Utc};
use sqlx::PgPool;
use uuid::Uuid;

use crate::{schema::device_sync_state::DeviceSyncState, utils::insigerror::InSigError};

use super::client_types;

pub async fn get_device_state(
    db: &PgPool,
    user_id: &String,
    state: &client_types::ClientDeviceSyncState,
) -> Result<DeviceSyncState, InSigError> {
    let mut fetched_state: Option<DeviceSyncState> = None;

    // Try to fetch using a server device ID and a client device ID
    if let Some(server_device_id) = state.server_device_id {
        let device_state = sqlx::query_as!(
            DeviceSyncState,
            "
            SELECT * 
            FROM insigfig.\"DeviceSyncState\"
            WHERE client_device_id = $1
                AND server_device_id = $2
                AND user_id = $3;",
            state.client_device_id,
            server_device_id,
            user_id
        )
        .fetch_one(db)
        .await
        .map_err(InSigError::map_db_err("Failed to fetch device state"))?;

        fetched_state = Some(device_state);
    }

    println!("{:#?}", state);
    // If no record found, or if there was no server device ID specified, try to query without a server device ID
    if fetched_state.is_none() {
        let device_state = sqlx::query_as!(
            DeviceSyncState,
            "
            SELECT * 
            FROM insigfig.\"DeviceSyncState\"
            WHERE client_device_id = $1
                AND user_id = $2;",
            state.client_device_id,
            user_id
        )
        .fetch_optional(db)
        .await
        .map_err(InSigError::map_db_err("Failed to fetch device state"))?;

        fetched_state = device_state
    }

    // If we found a matching record and return it
    if let Some(fetched_state) = fetched_state {
        // Before returning it, check if the client has specified a last_synced_at time. If so, save that (the client could have lost
        // its data for all we know)
        if let Some(last_synced_at) = state.last_synced_at {
            let device_state = sqlx::query_as!(DeviceSyncState, 
                "
                UPDATE insigfig.\"DeviceSyncState\"
                SET last_synced_at = $1
                WHERE client_device_id = $2
                    AND user_id = $3
                RETURNING *;",
                last_synced_at,
                state.client_device_id,
                user_id
            )
            .fetch_one(db)
            .await
            .map_err(
                InSigError::map_db_err("Could not update device sync state's last_synced_at column to match what the client is claiming it to be")
            )?;

            return Ok(device_state);
        } else {
            return Ok(fetched_state);
        }
    }

    // Otherwise, create a new device state record
    let new_device_state = sqlx::query_as!(DeviceSyncState, 
        "
        INSERT INTO insigfig.\"DeviceSyncState\" (user_id, server_device_id, client_device_id, last_synced_at, created_at)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;",
        user_id,
        Uuid::new_v4(), 
        state.client_device_id,
        chrono::Utc::now(), // TODO: figure out updating the time stamp, this probably doesn't work for now... but idk
        chrono::Utc::now()
    )
    .fetch_one(db)
    .await
  
        .map_err(InSigError::map_db_err("Failed to insert new device state"))?;

    Ok(new_device_state)
}

pub async fn update_device_state(
    db: &PgPool,
    prev_state: DeviceSyncState,
    using_last_synced_at: Option<DateTime<Utc>>,
) -> Result<DeviceSyncState, InSigError> {
    let last_synced_at = using_last_synced_at.unwrap_or_else(|| chrono::Utc::now());

    let updated_device_state = sqlx::query_as!(
        DeviceSyncState,
        "
        UPDATE insigfig.\"DeviceSyncState\"
        SET last_synced_at = $1
        WHERE client_device_id = $2
            AND server_device_id = $3
            AND user_id = $4
        RETURNING *;",
        last_synced_at,
        prev_state.client_device_id,
        prev_state.server_device_id,
        prev_state.user_id
    )
    .fetch_one(db)
    .await
    .map_err(InSigError::map_db_err("Failed to update device state"))?;

    Ok(updated_device_state)
}
