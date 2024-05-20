use crate::{schema::sync_token::SyncToken, utils::insigerror::InSigError};

use super::{
    category_actions::{self, convert_category_id_to_token_ref},
    client_types::{self, ClientSyncToken, MoneyTransactionDelta},
    sync_token_actions,
    sync_types::{SyncRecordParams, UpdatedRecordRequestParams},
};

/// Given a MoneyTransactionRecord (from the client), this function will either insert a
/// new MoneyTransactionRecord into the db, or will update the record.
/// Once this is done, a SyncToken will be passed back to the caller
pub async fn process_money_trx_delta(
    params: &mut SyncRecordParams<'_>,
    money_trx_delta: &client_types::MoneyTransactionDelta,
) -> Result<SyncToken, InSigError> {
    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_trx, sync_token) =
        sync_token_actions::get_or_update_server_sync_token(params, &money_trx_delta.sync_token)
            .await?;

    // If this is a new category record, then it's easy...
    // We just gotta create a new record for it
    if is_new_trx {
        insert_new_trx(params, &sync_token, money_trx_delta).await?;
        return Ok(sync_token);
    }

    // Otherwise, we need to find the old category record, and update it's properties from there
    update_existing_trx(params, &sync_token, money_trx_delta).await?;
    Ok(sync_token)
}

/// Assumes that a SyncToken has already been created for the new MoneyTransactionRecord
async fn insert_new_trx(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    money_trx_delta: &client_types::MoneyTransactionDelta,
) -> Result<(), InSigError> {
    // resolve the category refs
    let trx_category_id =
        category_actions::get_category_id(params, &money_trx_delta.category_ref).await?;
    let seller_id = category_actions::get_category_id(params, &money_trx_delta.seller_ref).await?;

    // Insert the new record into that assets table
    let _result = sqlx::query!(
        "INSERT INTO insigfig.\"MoneyTransactionRecord\" (sync_token_id, user_id, title, notes, category_ref, seller_ref, date, amount_change)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8);",
        sync_token.id,
        params.user_id,
        money_trx_delta.title,
        money_trx_delta.notes, 
        trx_category_id,
        seller_id, 
        money_trx_delta.date, 
        money_trx_delta.amount_change.into()
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to insert a new money transaction records into the MoneyTransactionRecord table",
        None,
    ))?;

    Ok(())
}

/// Assumes that there is already a transaction record for the given SyncToken.
/// Updates the transaction record's data points
async fn update_existing_trx(
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
    money_trx_delta: &client_types::MoneyTransactionDelta,
) -> Result<(), InSigError> {
    // resolve the category refs
    let trx_category_id =
        category_actions::get_category_id(params, &money_trx_delta.category_ref).await?;
    let seller_id = category_actions::get_category_id(params, &money_trx_delta.seller_ref).await?;

    let _result = sqlx::query!(
        "UPDATE insigfig.\"MoneyTransactionRecord\"
        SET 
            title = $1, 
            notes = $2, 
            category_ref = $3, 
            seller_ref = $4, 
            date = $5, 
            amount_change = $6
        WHERE sync_token_id = $7;",
        money_trx_delta.title,
        money_trx_delta.notes,
        trx_category_id,
        seller_id,
        money_trx_delta.date,
        money_trx_delta.amount_change,
        sync_token.id
    )
    .execute(params.db.as_mut())
    .await
    .map_err(|err| {
        InSigError::build(
            "Failed to update existing transaction record in the MoneyTransactionRecord table",
        )
        .error_obj(err.into())
    })?;

    Ok(())
}

pub async fn get_updated_money_transactions(
    params: &mut UpdatedRecordRequestParams<'_>,
) -> Result<(), InSigError> {
    // Coerce the last_synced_at date to be sometime in the past
    let last_synced_at = params.device_state.last_synced_at;
    //.or_else(|| chrono::Utc.timestamp_nanos(0).into());

    // Get all category records where:
    // - The category is owned by the user
    // - The category was last synced by a device different than the one that belongs to the current request
    // - OR (if the prev statement was false) if the time was older
    let transactions = sqlx::query!("
        SELECT title, notes, category_ref, seller_ref, date, amount_change, insigfig.\"SyncToken\".*
        FROM insigfig.\"MoneyTransactionRecord\"
        INNER JOIN insigfig.\"SyncToken\" ON insigfig.\"MoneyTransactionRecord\".sync_token_id = insigfig.\"SyncToken\".id 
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
                "Failed to query while attempting to find all transaction records that should be sent to the client",
                None
            )
        )?;

    // Map the result returned from the database into structs we can return
    for trx in transactions {
        let client_token = ClientSyncToken {
            id: client_types::SyncTokenRef {
                token_id: Some(trx.token_id),
                transient_id: None,
            },
            sync_status: trx.sync_status.to_owned(),
            created_at: trx.created_at,
            soft_deleted_at: trx.soft_deleted_at,
            hard_deleted_at: trx.hard_deleted_at,
            last_synced_at: Some(trx.last_synced_at),
            last_updated_at: Some(trx.last_updated_at),
        };

        let category_ref = convert_category_id_to_token_ref(params, Some(trx.category_ref))
            .await?.ok_or_else(|| {
                InSigError::simple(
                "Couldn't find a valid category ref for a transaction", 
                "This happened while trying to fetch records that need to be sent back to the client.")
        })?;

        let seller_ref = convert_category_id_to_token_ref(params, Some(trx.seller_ref))
            .await?.ok_or_else(|| {
                InSigError::simple(
                "Couldn't find a valid seller category ref for a transaction", 
                "This happened while trying to fetch records that need to be sent back to the client.")
        })?;

        let trx_delta = MoneyTransactionDelta {
            title: trx.title,
            category_ref: category_ref,
            seller_ref: seller_ref,
            date: trx.date,
            amount_change: trx.amount_change,
            notes: trx.notes,
            sync_token: client_token,
        };

        params.response_cache.add_money_trx(trx_delta);
    }

    Ok(())
}
