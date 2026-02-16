use uuid::Uuid;

use crate::{schema::sync_token::SyncToken, utils::insigerror::InSigError};

use super::{
    client_types::{self, CategoryDelta, ClientSyncToken},
    sync_token_actions,
    sync_types::SyncRecordParams,
    sync_types::UpdatedRecordRequestParams,
};

/// Given a CategoryRecord (from the client), this function will either insert a
/// new CategoryRecord into the db, or will update the record.
/// Once this is done, a SyncToken will be passed back to the caller
pub async fn process_category_delta(
    params: &mut SyncRecordParams<'_>,
    category_delta: &client_types::CategoryDelta,
) -> Result<SyncToken, InSigError> {
    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_category, sync_token) =
        sync_token_actions::get_or_update_server_sync_token(params, &category_delta.sync_token)
            .await?;

    // If this is a new category record, then it's easy...
    // We just gotta create a new record for it
    if is_new_category {
        insert_new_category(params, &sync_token, category_delta).await?;
        return Ok(sync_token);
    }

    // Otherwise, we need to find the old category record, and update it's properties from there
    update_existing_category(params, &sync_token, category_delta).await?;
    Ok(sync_token)
}

/// Assumes that a SyncToken has already been created for the new CategoryRecord
async fn insert_new_category(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    category_delta: &client_types::CategoryDelta,
) -> Result<(), InSigError> {
    // Insert the new record into that assets table
    let _result = sqlx::query!(
        "INSERT INTO insigfig.\"CategoryRecord\" (sync_token_id, user_id, name, descriptor)
        VALUES ($1, $2, $3, $4);",
        sync_token.id,
        params.user_id,
        category_delta.name,
        category_delta.descriptor
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to insert a new category into the CategoryRecord table",
        None,
    ))?;

    Ok(())
}

/// Assumes that there is already a category record for the given SyncToken.
/// Updates the category record's name and descriptor
async fn update_existing_category(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    category_delta: &client_types::CategoryDelta,
) -> Result<(), InSigError> {
    let _result = sqlx::query!(
        "UPDATE insigfig.\"CategoryRecord\"
        SET name = $1, descriptor = $2
        WHERE sync_token_id = $3;",
        category_delta.name,
        category_delta.descriptor,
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

/// Given a SyncTokenRef, this function will return the CategoryRecord.id column that it references
pub async fn get_category_id(
    params: &mut SyncRecordParams<'_>,
    sync_token_ref: &client_types::SyncTokenRef,
) -> Result<i32, InSigError> {
    let mut resolved_server_token_id: Option<Uuid> = None;

    // If there is a token ID that the server should already have stored, then use that
    if let Some(server_token_id) = sync_token_ref.token_id {
        resolved_server_token_id = Some(server_token_id);
    }
    // If there is no server ID but there is a transient ID instead,
    // then use the constructed map to figure out if we have a category that was newly inserted
    else if let Some(transient_id) = &sync_token_ref.transient_id {
        resolved_server_token_id = params.transient_id_map.get(transient_id).copied();
    }

    // We now expect that there is a token ID. Otherwise, we should inform the client something went wrong here
    let resolved_token_id = resolved_server_token_id.ok_or_else(|| {
        let token_ref_to_string = format!("{:#?}", sync_token_ref);
        let message_string = concat!(
            "This might happen due to the order of object deltas being processed incorrectly ",
            "(such as a category not yet being inserted before being used). Here is the ",
            "sync token reference that was passed to the server: \n"
        );
        InSigError::build("Could not convert a sync token reference to a valid token_id.")
            .msg(format!("{} {}", message_string, token_ref_to_string))
    })?;

    // Now that we have a server token_id, we can look up the CategoryRecord that it belongs to
    let result = sqlx::query!(
        "SELECT insigfig.\"CategoryRecord\".id 
        FROM insigfig.\"CategoryRecord\"
        INNER JOIN insigfig.\"SyncToken\" ON insigfig.\"CategoryRecord\".sync_token_id = insigfig.\"SyncToken\".id 
        WHERE insigfig.\"SyncToken\".token_id = $1 AND insigfig.\"SyncToken\".user_id = $2;",
        resolved_token_id,
        params.user_id,
    )
    .fetch_one(params.db.as_mut())
    .await
    .map_err(
        InSigError::map_db_err(
            "Failed to retrieve a category record from it's client ID ref. This will fail if we couldn't find a CategoryRecord that belongs to the passed sync token.", 
    Some(format!("resolved_token_id=[{}] user_id=[{}]", resolved_token_id, params.user_id).as_str())
        )
    )?;

    // Finally, return the CategoryRecord.id of whatever we found
    Ok(result.id)
}

pub async fn get_updated_categories(
    params: &mut UpdatedRecordRequestParams<'_>,
) -> Result<(), InSigError> {
    // Coerce the last_synced_at date to be sometime in the past
    let last_synced_at = params.device_state.last_synced_at;
    //.or_else(|| chrono::Utc.timestamp_nanos(0).into());

    // Get all category records where:
    // - The category is owned by the user
    // - The category was last synced by a device different than the one that belongs to the current request
    // - OR (if the prev statement was false) if the time was older
    let categories = sqlx::query!("
        SELECT name, descriptor, insigfig.\"SyncToken\".*
        FROM insigfig.\"CategoryRecord\"
        INNER JOIN insigfig.\"SyncToken\" ON insigfig.\"CategoryRecord\".sync_token_id = insigfig.\"SyncToken\".id 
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
            params.fetch_all_records_since_last_synced_at,
        ).fetch_all(params.db.as_mut())
        .await
        .map_err(
            InSigError::map_db_err(
                "Failed to query while attempting to find all category records that should be sent to the client",
                None
            )
        )?;

    // Map the result returned from the database into structs we can return
    for category in categories {
        let client_token = ClientSyncToken {
            id: client_types::SyncTokenRef {
                token_id: Some(category.token_id),
                transient_id: None,
            },
            sync_status: category.sync_status.to_owned(),
            created_at: category.created_at,
            soft_deleted_at: category.soft_deleted_at,
            hard_deleted_at: category.hard_deleted_at,
            last_synced_at: Some(category.last_synced_at),
            last_updated_at: Some(category.last_updated_at),
        };

        let category = CategoryDelta {
            name: category.name,
            descriptor: category.descriptor,
            sync_token: client_token,
        };

        params.response_cache.add_category(category);
    }

    Ok(())
}

/// Given a category record ID, this function will fetch it's sync token and return a client_types::SyncTokenRef
pub async fn convert_category_id_to_token_ref(
    params: &mut UpdatedRecordRequestParams<'_>,
    category_id: Option<i32>,
) -> Result<Option<client_types::SyncTokenRef>, InSigError> {
    let category = sqlx::query!(
        "SELECT insigfig.\"SyncToken\".*, insigfig.\"CategoryRecord\".name, insigfig.\"CategoryRecord\".descriptor 
        FROM insigfig.\"SyncToken\"
        INNER JOIN insigfig.\"CategoryRecord\" ON insigfig.\"SyncToken\".id = insigfig.\"CategoryRecord\".sync_token_id
        WHERE insigfig.\"CategoryRecord\".id = $1;",
        category_id
    ).fetch_optional(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Could not get the sync token associated with a category",
            None,
        ))?;

    if let Some(category) = category {
        let saved_token_id = category.token_id;
        // Add the category record to the list of things to send to the client
        let client_category_record = CategoryDelta {
            name: category.name,
            descriptor: category.descriptor,
            sync_token: ClientSyncToken::from_model(
                &SyncToken {
                    id: category.id,
                    user_id: category.user_id,
                    token_id: category.token_id,
                    synced_by_device_id: category.synced_by_device_id,
                    sync_status: category.sync_status,
                    last_synced_at: category.last_synced_at,
                    last_updated_at: category.last_updated_at,
                    created_at: category.created_at,
                    soft_deleted_at: category.soft_deleted_at,
                    hard_deleted_at: category.hard_deleted_at,
                },
                None,
            ),
        };

        params.response_cache.add_category(client_category_record);

        return Ok(Some(client_types::SyncTokenRef {
            token_id: Some(saved_token_id),
            transient_id: None,
        }));
    }
    Ok(None)
}
