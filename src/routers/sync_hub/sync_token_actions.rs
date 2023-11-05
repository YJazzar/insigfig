use uuid::Uuid;

use crate::{schema::sync_token::SyncToken, utils::insigerror::InSigError};

use super::client_types;
use super::sync_types::SyncRecordParams;

/// Given a client sync token, this function will either:
/// 1. Fetch the equivalent server sync token (if it already exists)
/// 2. Creates a new token
/// Returns: (<true when a new sync token was created>, <the sync token record>)
pub async fn update_server_sync_token(
    params: &SyncRecordParams<'_>,
    client_token: &client_types::ClientSyncToken,
) -> Result<(bool, SyncToken), InSigError> {
    if let Some(token_id) = client_token.id.token_id {
        // Query the database for an existing token based on the server token.
        // If it returns nothing, we assume we need to create a token
        if let Some(mut existing_sync_token) = sqlx::query_as!(
            SyncToken,
            "SELECT * FROM insigfig.\"SyncToken\"
        WHERE token_id = $1 AND user_id = $2",
            token_id,
            params.user_id
        )
        .fetch_optional(params.db)
        .await
        .map_err(|err| {
            InSigError::build("Failed to retrieve a sync token record using the client reflection")
                .error_obj(err.into())
        })? {
            // Attach the new timestamps as reported by the client
            existing_sync_token.sync_status = client_token.sync_status.to_owned();
            existing_sync_token.soft_deleted_at = client_token.soft_deleted_at;
            existing_sync_token.hard_deleted_at = client_token.hard_deleted_at;
            existing_sync_token.last_updated_at = client_token
                .last_updated_at
                .unwrap_or_else(|| chrono::Utc::now());

            // Update the existing record
            let new_model = update_sync_token(params, existing_sync_token).await?;

            return Ok((false, new_model));
        }

        // Reaching here should be rare, but it might mean a few possibilities:
        //      1. The database somehow had the record deleted from it, and the client passed in the token that the deleted record contained
        //      2. The database the user is connecting to right now is completely different from the one they used to create the record.
        // In this case, we will still treat it as if the client is trying to create a new record, though this means we'll need to create
        //  a new token ID as it's not guaranteed that the one the client passed will actually be unique in this database too.
        //  It is up to the client to use the transient ID that it passes here to ensure the server token is being updated there too
    }

    // Otherwise, create a new record
    let new_sync_token = insert_sync_token_from_client(&params, client_token).await?;
    Ok((true, new_sync_token))
}

/// When a sync token is created by the client, this function will handle creating the equivalent server-side sync token
async fn insert_sync_token_from_client(
    params: &SyncRecordParams<'_>,
    client_token: &client_types::ClientSyncToken,
) -> Result<SyncToken, InSigError> {
    // TODO: what if the client passed values for last_synced_at and last_updated_at were None/null?
    let insert_result = sqlx::query_as!(SyncToken,
        "INSERT INTO insigfig.\"SyncToken\" (user_id, token_id, synced_by_device_id, sync_status, last_synced_at, soft_deleted_at, hard_deleted_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        RETURNING *;",
        params.user_id, Uuid::new_v4(), params.device_id, client_token.sync_status, client_token.last_synced_at, client_token.soft_deleted_at, client_token.hard_deleted_at
    ).fetch_one(params.db)
    .await
    .map_err(InSigError::map_db_err("Failed to insert new sync token into SyncToken table"));

    insert_result
}

async fn update_sync_token(
    params: &SyncRecordParams<'_>,
    mut token: SyncToken,
) -> Result<SyncToken, InSigError> {
    token.last_synced_at = chrono::Utc::now();
    token.synced_by_device_id = Some(params.device_id);

    let update_result = sqlx::query_as!(
        SyncToken,
        "UPDATE insigfig.\"SyncToken\" 
            SET synced_by_device_id = $1, 
                sync_status = $2, 
                last_synced_at = $3, 
                soft_deleted_at = $4, 
                hard_deleted_at = $5
            RETURNING *;",
        token.synced_by_device_id,
        token.sync_status,
        token.last_synced_at,
        token.soft_deleted_at,
        token.hard_deleted_at
    )
    .fetch_one(params.db)
    .await
    .map_err(InSigError::map_db_err(
        "Failed to updated existing sync token into SyncToken table",
    ));

    return update_result;
}
