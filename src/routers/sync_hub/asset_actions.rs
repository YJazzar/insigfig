use std::path::Path;
use std::path::PathBuf;

use super::client_types::{AssetDelta, CategoryDelta, ClientSyncToken, SyncTokenRef};
use crate::file_server::asset_descriptor::AssetDescriptor;
use crate::file_server::FileServer;
use crate::routers::sync_hub::client_types;
use crate::routers::sync_hub::sync_token_actions;
use crate::routers::sync_hub::sync_types::{SyncRecordParams, UpdatedRecordRequestParams};
use crate::schema::device_sync_state::DeviceSyncState;
use crate::schema::sync_token::SyncToken;
use crate::utils::insigerror::InSigError;
use crate::utils::multipart_parser::MultipartParsedField;

pub async fn get_asset_path(
    params: &mut SyncRecordParams<'_>,
    asset_delta: &AssetDelta,
) -> Result<PathBuf, InSigError> {
    let (is_existing_path, asset_path) =
        FileServer::get_path_for_asset(params, asset_delta, false).await?;
    if !is_existing_path {
        return Err(InSigError::simple("The API FileServer::get_path_for_asset() created a new asset filepath. This should never happen inside of asset_actions::get_asset_data()",
        "Check that the underlying API didn't change/any of the assumptions around this function have changed."));
    }

    // let data: Vec<u8> = FileServer::read_asset(&asset_path);

    Ok(asset_path)
}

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

    let (is_existing_path, new_path) =
        FileServer::get_path_for_asset(params, &asset_delta, true).await?;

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
            server_file_path,
            video_duration,
            asset_creation_date,
            asset_modification_date
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
        RETURNING id;",
        sync_token.id,
        params.user_id,
        asset_delta.caption,
        asset_delta.file_name,
        asset_delta.original_identifier,
        asset_delta.asset_type,
        asset_delta.asset_descriptor.to_client(),
        params.device_id,
        size,
        server_file_path.to_str(), // Might be lossy lol
        asset_delta.video_duration, 
        asset_delta.asset_creation_date, 
        asset_delta.asset_modification_date,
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
        "UPDATE 
            insigfig.\"AssetRecord\" 
        SET 
            caption = $1, 
            client_file_name = $2, 
            client_identifier = $3, 
            asset_type = $4, 
            asset_descriptor = $5, 
            src_device_id = $6, 
            file_size = $7, 
            server_file_path = $8,
            video_duration = $9,
            asset_creation_date = $10,
            asset_modification_date = $11
        WHERE 
            sync_token_id = $12;",
        asset_delta.caption,
        asset_delta.file_name,
        asset_delta.original_identifier,
        asset_delta.asset_type,
        asset_delta.asset_descriptor.to_client(),
        params.device_id,
        size,
        server_file_path.to_str(), // Might be lossy lol
        asset_delta.video_duration, 
        asset_delta.asset_creation_date, 
        asset_delta.asset_modification_date,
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

pub async fn get_asset_id(
    params: &mut SyncRecordParams<'_>,
    asset_sync_token: &SyncTokenRef,
) -> Result<Option<i32>, InSigError> {
    let server_token_id = match asset_sync_token.token_id {
        Some(token) => token,
        None => return Ok(None),
    };

    // Now that we have a server token_id, we can look up the CategoryRecord that it belongs to
    let result = sqlx::query!(
        "SELECT 
            insigfig.\"AssetRecord\".id
        FROM 
            insigfig.\"AssetRecord\"
        INNER JOIN 
            insigfig.\"SyncToken\" ON insigfig.\"AssetRecord\".sync_token_id = insigfig.\"SyncToken\".id
        WHERE 
            insigfig.\"SyncToken\".token_id = $1 
            AND insigfig.\"SyncToken\".user_id = $2;",
        server_token_id,
        params.user_id,
    )
        .fetch_optional(params.db.as_mut())
        .await
        .map_err(
            InSigError::map_db_err(
                "Failed to retrieve an asset record from it's client sync token ref. This will fail if we couldn't find a AssetRecord that belongs to the passed sync token.",
                Some(format!("server_token_id=[{:?}] user_id=[{}]",  server_token_id, params.user_id).as_str())
            )
        )?;

    if let Some(fetched_asset) = result {
        return Ok(Some(fetched_asset.id));
    }

    return Ok(None);
}

pub async fn get_updated_assets(
    params: &mut UpdatedRecordRequestParams<'_>,
) -> Result<(), InSigError> {
    let last_synced_at = params.device_state.last_synced_at;

    // TODO: this is a design question
    // Should I send back all the asset tokens that aren't attached to a recipe?
    // Right now, recipe assets and recipe thumbnails are the only assets that could
    // be saved to the server so it doesn't matter now, but in the future when we start
    // backing up all the device's images, then this will matter.

    // If we do start sending back all assets, then it means all images from all devices
    // will exist on all devices, which may or may not be ideal.

    // Get all asset records where:
    // - The asset is owned by the user
    // - The asset was last synced by a device different than the one that belongs to the current request
    // - OR (if the prev statement was false) if the time was older
    let assetsToSend = sqlx::query!("
        SELECT 
            caption, 
            client_file_name, 
            client_identifier,
            video_duration,
            asset_creation_date,
            asset_modification_date,
            asset_type, 
            asset_descriptor, 
            file_size, 
            server_file_path, 
            tags, 
            insigfig.\"DeviceSyncState\".server_device_id as src_server_device_id, \
            insigfig.\"SyncToken\".*
        FROM 
            insigfig.\"AssetRecord\"
        INNER JOIN 
            insigfig.\"SyncToken\" ON insigfig.\"AssetRecord\".sync_token_id = insigfig.\"SyncToken\".id 
        INNER JOIN \
            insigfig.\"DeviceSyncState\" ON insigfig.\"DeviceSyncState\".id = insigfig.\"AssetRecord\".src_device_id
        WHERE 
            insigfig.\"SyncToken\".user_id = $1
            AND insigfig.\"SyncToken\".last_synced_at >= $2

            -- Sometimes, the device will request to download records that itself is marked as the synced_by_device_id
            -- This clause essentially means: if fetch_all_records_since_last_synced_at, then always send the record, 
            --  otherwise, only send the record if it was synced by a different device
            AND (
                (insigfig.\"SyncToken\".synced_by_device_id <> $3 AND $4 = false)
                OR ($4 = true)
            )
         ",
         params.user_id,
         last_synced_at,
         params.device_state.id, 
         params.fetch_all_records_since_last_synced_at
     ).fetch_all(params.db.as_mut())
     .await
     .map_err(
         InSigError::map_db_err(
             "Failed to query while attempting to find all category records that should be sent to the client",
             None
         )
     )?;

    // Map the result returned from the database into structs we can return
    for asset in assetsToSend {
        let client_token = ClientSyncToken {
            id: client_types::SyncTokenRef {
                token_id: Some(asset.token_id),
                transient_id: None,
            },
            sync_status: asset.sync_status.to_owned(),
            created_at: asset.created_at,
            soft_deleted_at: asset.soft_deleted_at,
            hard_deleted_at: asset.hard_deleted_at,
            last_synced_at: Some(asset.last_synced_at),
            last_updated_at: Some(asset.last_updated_at),
        };

        let asset_delta = AssetDelta {
            caption: asset.caption,
            file_name: asset.client_file_name,
            video_duration: asset.video_duration,
            asset_creation_date: asset.asset_creation_date,
            asset_modification_date: asset.asset_modification_date,
            original_identifier: asset.client_identifier,
            asset_type: asset.asset_type,
            asset_descriptor: AssetDescriptor::from_client(&asset.asset_descriptor),
            src_server_device_id: asset.src_server_device_id,
            sync_token: client_token,
        };

        params.response_cache.add_asset(asset_delta);
    }

    Ok(())
}
