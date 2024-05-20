use chrono::TimeZone;
use chrono::{DateTime, Utc};
use sqlx::PgConnection;
use uuid::Uuid;

use crate::utils::insigsuccess::InSigSuccess;
use crate::utils::InSigResponseType;
use crate::{schema::device_sync_state::DeviceSyncState, utils::insigerror::InSigError};

use super::sync_types::{SyncPacketCache, UpdatedRecordRequestParams};
use super::{asset_actions, category_actions, client_types, money_trx_actions, recipe_actions};

pub async fn get_device_state(
    db: &mut PgConnection,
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
        .fetch_one(db.as_mut())
        .await
        .map_err(
            InSigError::map_db_err(
                "Failed to fetch device state.", 
                Some(concat!("This is likely because an invalid server_device_id was passed in. ",
                "Perhaps the device record (from 'DeviceSyncState') was deleted? ", 
                "Or it could be that the device is sending the wrong server_device_id meant for a different environment."))
            )
        )?;

        fetched_state = Some(device_state);
    }

    tracing::debug!("Device state fetched: {:#?}", state);

    // If no record found, or if there was no server device ID specified, try to query without a server device ID.
    // This query will most likely fail, but it tries to catch cases when the same client tries to sync, but never
    // stores its own server_device_id (or for some reason lost it)
    if fetched_state.is_none() {
        let device_state = sqlx::query_as!(
            DeviceSyncState,
            "SELECT * 
            FROM insigfig.\"DeviceSyncState\"
            WHERE client_device_id = $1
                AND user_id = $2;",
            state.client_device_id,
            user_id
        )
        .fetch_optional(db.as_mut())
        .await
        .map_err(InSigError::map_db_err("Failed to fetch device state", None))?;

        fetched_state = device_state
    }

    // If we found a matching record and return it
    if let Some(fetched_state) = fetched_state {
        // Before returning it, check if the client has specified a last_synced_at time. If so, save that (the client could have lost
        // its data for all we know)
        if let Some(last_synced_at) = state.last_synced_at {
            return update_device_state(db, fetched_state, Some(last_synced_at)).await;
        } else {
            return update_device_state(db, fetched_state, Some(Utc.timestamp_nanos(0).into()))
                .await;
        }

        // If no update is needed for the last_synced_at column, then we can just return the info we have
        return Ok(fetched_state);
    }

    // Otherwise, create a new device state record
    let new_device_state = sqlx::query_as!(DeviceSyncState,
        "INSERT INTO insigfig.\"DeviceSyncState\" (user_id, server_device_id, client_device_id, last_synced_at, created_at)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;",
        user_id,
        Uuid::new_v4(),
        state.client_device_id,
        chrono::Utc.timestamp_nanos(0).into(),
        chrono::Utc::now()
    )
    .fetch_one(db)
    .await
        .map_err(InSigError::map_db_err("Failed to insert new device state", None))?;

    Ok(new_device_state)
}

/// Can be used to update the DeviceSyncState.last_synced_at column. Usually done after the device pulls in any new updates the from the server
pub async fn update_device_state(
    db: &mut PgConnection,
    prev_state: DeviceSyncState,
    using_last_synced_at: Option<DateTime<Utc>>,
) -> Result<DeviceSyncState, InSigError> {
    let last_synced_at = using_last_synced_at.unwrap_or_else(chrono::Utc::now);

    tracing::debug!(
        "Updating device's last_synced_at time to be: {}",
        last_synced_at
    );

    let updated_device_state = sqlx::query_as!(
        DeviceSyncState,
        "UPDATE insigfig.\"DeviceSyncState\"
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
    .map_err(InSigError::map_db_err("Could not update device sync state's last_synced_at column to match what the client is claiming it to be", None))?;

    Ok(updated_device_state)
}

pub async fn get_device_updates(
    user_id: String,
    trx: &mut PgConnection,
    device_state: &client_types::ClientDeviceSyncState,
) -> InSigResponseType<client_types::SyncPacket> {
    // Get the device state, which will dictate what records we'll need to fetch for this request
    let old_device_state = get_device_state(&mut *trx, &user_id, device_state).await?;

    // Create the sync packet cache, and start fetching all relevant records
    let mut params = UpdatedRecordRequestParams {
        db: &mut *trx,
        user_id,
        device_state: old_device_state,
        response_cache: SyncPacketCache::new(),
        fetch_all_records_since_last_synced_at: device_state.fetch_all_records_since_last_synced_at,
    };
    recipe_actions::get_updated_recipes(&mut params).await?;
    category_actions::get_updated_categories(&mut params).await?;
    asset_actions::get_updated_assets(&mut params).await?;
    money_trx_actions::get_updated_money_transactions(&mut params).await?;

    // Update the device state's last synced at time
    let updated_device_state = update_device_state(params.db, params.device_state, None).await?;

    // Convert the sync packet cache to the actual sync packet structure and return it
    let sync_packet = params
        .response_cache
        .convert_to_packet(updated_device_state);

    Ok(InSigSuccess::new(sync_packet))
}
