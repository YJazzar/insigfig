use crate::file_server::FileServer;
use crate::routers::sync_hub::client_types;
use crate::routers::sync_hub::sync_token_actions;
use crate::routers::sync_hub::sync_types::SyncRecordParams;
use crate::schema::sync_token::SyncToken;
use crate::utils::insigerror::InSigError;
use crate::utils::multipart_parser::MultipartParsedField;

use super::client_types::AssetDelta;

pub async fn process_asset_delta(
    params: &mut SyncRecordParams<'_>,
    asset_delta: AssetDelta,
    asset_data: &MultipartParsedField,
) -> Result<client_types::ClientSyncToken, InSigError> {
    if FileServer::check_asset_exists(
        &params.user_id,
        &asset_delta.asset_descriptor,
        &asset_delta.file_name.to_owned(),
    ) {
        tracing::error!("An asset already exists");
        Err(InSigError::simple(
            "A duplicate upload was detected.",
            format!(
                "The image '{}' already exists on the server. Are you uploading a duplicate image?",
                asset_delta.file_name
            ),
        ))?
    }
    // Download the asset, then retrieve the server path and the asset's size in bytes
    let (server_path, size) = FileServer::store_photo(
        &params.user_id,
        &asset_delta.asset_descriptor,
        &asset_data.bytes,
        &asset_delta.file_name,
    )
    .await?;
    let size: i64 = size.try_into().map_err(|_| {
        InSigError::build("Image size is too large. (Couldn't safely cast a u64 -> i64).")
    })?;

    tracing::debug!("Finished file download. Got a size of {size}");

    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_asset, sync_token) =
        sync_token_actions::get_or_update_server_sync_token(params, &asset_delta.sync_token)
            .await?;

    if is_new_asset {
        insert_new_asset(params, &sync_token, &asset_delta, size, &server_path).await?;
    }

    // todo handle all results from hre gracefully
    // match result {
    //     Ok(_) => commit_transaction(trx).await?,
    //     Err(_) => rollback_transaction(trx).await?,
    // };

    tracing::debug!("FINISHED and returning");
    Ok(client_types::ClientSyncToken::from_model(
        &sync_token,
        asset_delta.sync_token.id.transient_id.to_owned(),
    ))
}

// TODO: make an update thingy

/// Assumes that a SyncToken has already been created for the new AssetRecord
async fn insert_new_asset(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    asset_delta: &client_types::AssetDelta,
    size: i64,
    server_file_path: &String,
) -> Result<(), InSigError> {
    // Insert the new record into that assets table
    // TODO: insert the values
    let _result = sqlx::query!(
        "INSERT INTO insigfig.\"AssetRecord\" (
            sync_token_id, 
            user_id, caption, 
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
        server_file_path
    )
    .fetch_one(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to insert new photo into assets table",
        None,
    ))?;

    Ok(())
}
