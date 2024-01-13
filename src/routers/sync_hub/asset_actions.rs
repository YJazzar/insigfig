use std::path::Path;
use std::path::PathBuf;

use super::client_types::AssetDelta;
use crate::file_server::FileServer;
use crate::routers::sync_hub::client_types;
use crate::routers::sync_hub::sync_token_actions;
use crate::routers::sync_hub::sync_types::SyncRecordParams;
use crate::schema::device_sync_state::DeviceSyncState;
use crate::schema::sync_token::SyncToken;
use crate::utils::insigerror::InSigError;
use crate::utils::multipart_parser::MultipartParsedField;

pub async fn process_asset_delta(
    params: &mut SyncRecordParams<'_>,
    device_state: &DeviceSyncState,
    asset_delta: AssetDelta,
    asset_data: &MultipartParsedField,
) -> Result<client_types::ClientSyncToken, InSigError> {
    if device_state.server_device_id != asset_delta.src_server_device_id {
        return Err(InSigError::simple(
            "Cannot sync an asset if the src_server_device_id does not match the device sending the request",
            "Make sure the device syncing/uploading the asset is registered and is populating the src_server_device_id correctly.",
        ));
    }

    let (is_existing_path, new_path) = FileServer::get_path_for_asset(params, &asset_delta).await?;

    let mut backup_path: Option<PathBuf> = None;
    if is_existing_path {
        backup_path = Some(FileServer::move_asset_to_backup(&new_path)?);
    }

    let result: Result<SyncToken, InSigError> =
        save_asset_and_update_record(params, &asset_data, &asset_delta, &new_path).await;

    match result {
        Ok(sync_token) => {
            // If we had a backup path defined, that means we can simply clear out the old file now that
            // we've confirmed the upload was successful
            if let Some(backup_path) = backup_path {
                FileServer::delete_backup_asset(backup_path.as_path())?;
            }

            tracing::debug!("FINISHED and returning");
            Ok(client_types::ClientSyncToken::from_model(
                &sync_token,
                asset_delta.sync_token.id.transient_id.to_owned(),
            ))
        }
        Err(err) => {
            if let Some(backup_path) = backup_path {
                FileServer::reinstate_backup_asset(backup_path.as_path(), new_path.as_path())?;
            }

            Err(err)?
        }
    }
}

async fn save_asset_and_update_record(
    params: &mut SyncRecordParams<'_>,
    asset_data: &MultipartParsedField,
    asset_delta: &AssetDelta,
    path_to_save: &PathBuf,
) -> Result<SyncToken, InSigError> {
    // Download the asset, then retrieve the server path and the asset's size in bytes
    let size = FileServer::store_photo(path_to_save.as_path(), &asset_data.bytes).await?;

    let size: i64 = size.try_into().map_err(|_| {
        InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).").msg(
            format!(
                "This happened while processing the asset: {:#?}",
                asset_delta
            ),
        )
    })?;

    tracing::debug!("Finished file download. Got a size of {size}");

    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_asset, sync_token) =
        sync_token_actions::get_or_update_server_sync_token(params, &asset_delta.sync_token)
            .await?;

    if is_new_asset {
        insert_new_asset(params, &sync_token, &asset_delta, size, &path_to_save).await?;
    } else {
        update_existing_asset(params, &sync_token, &asset_delta, size, &path_to_save).await?;
    }

    Ok(sync_token)
}

/// Assumes that a SyncToken has already been created for the new AssetRecord
async fn insert_new_asset(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    asset_delta: &client_types::AssetDelta,
    size: i64,
    server_file_path: &Path,
) -> Result<(), InSigError> {
    // Insert the new record into that assets table
    // TODO: insert the values
    let _result = sqlx::query!(
        "INSERT INTO insigfig.\"AssetRecord\" (
            sync_token_id, 
            user_id,
            caption, 
            client_file_name, 
            client_identifier, 
            asset_type, 
            asset_descriptor, 
            src_device_id, 
            file_size, 
            server_file_path
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
        RETURNING *;",
        sync_token.id,
        params.user_id,
        asset_delta.caption,
        asset_delta.file_name,
        asset_delta.original_identifier,
        asset_delta.asset_type,
        asset_delta.asset_descriptor.to_client(),
        params.device_id,
        size,
        server_file_path.to_str() // Might be lossy lol
    )
        .fetch_one(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Failed to insert new photo into assets table",
            None,
        ))?;

    Ok(())
}

/// Assumes that there is already an asset record for the given SyncToken.
/// Updates the asset record's info
async fn update_existing_asset(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    asset_delta: &client_types::AssetDelta,
    size: i64,
    server_file_path: &Path,
) -> Result<(), InSigError> {
    let _result = sqlx::query!(
        "UPDATE insigfig.\"AssetRecord\" SET 
        caption = $1, 
        client_file_name = $2, 
        client_identifier = $3, 
        asset_type = $4, 
        asset_descriptor = $5, 
        src_device_id = $6, 
        file_size = $7, 
        server_file_path = $8
        WHERE sync_token_id = $9;",
        asset_delta.caption,
        asset_delta.file_name,
        asset_delta.original_identifier,
        asset_delta.asset_type,
        asset_delta.asset_descriptor.to_client(),
        params.device_id,
        size,
        server_file_path.to_str(), // Might be lossy lol
        sync_token.id
    )
        .execute(params.db.as_mut())
        .await
        .map_err(|err| {
            InSigError::build("Failed to update existing category into CategoryRecord table")
                .error_obj(err.into())
        })?;

    Ok(())
}
