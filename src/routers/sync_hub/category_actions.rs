use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, Condition, EntityTrait, QueryFilter, QueryTrait,
};
use uuid::Uuid;

use crate::{
    old_schema::{self},
    utils::insigerror::InSigError,
};

use super::{
    client_types, sync_token_actions, sync_types::SyncRecordParams,
    sync_types::UpdatedRecordRequestParams,
};

pub async fn process_category_delta(
    params: &SyncRecordParams<'_>,
    category_delta: &client_types::CategoryDelta,
) -> Result<old_schema::sync_token::Model, InSigError> {
    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_category, sync_token) =
        sync_token_actions::update_server_sync_token(params, &category_delta.sync_token).await?;

    // If this is a new category record, then it's easy...
    // We just gotta create a new record for it
    if is_new_category {
        let new_category = old_schema::category_record::ActiveModel {
            id: ActiveValue::NotSet,
            sync_token_id: ActiveValue::Set(sync_token.id),
            user_id: ActiveValue::Set(params.user_id.clone()),
            name: ActiveValue::Set(category_delta.name.to_owned()),
            descriptor: ActiveValue::Set(category_delta.descriptor.to_owned()),
        };

        new_category.insert(params.db).await.map_err(|err| {
            InSigError::build("Failed to insert a new category into the CategoryRecord table")
                .error_obj(err.into())
        })?;

        return Ok(sync_token);
    }

    // Otherwise, we need to find the old category record, and update it's properties from there
    if let Ok(Some(existing_category_model)) = old_schema::category_record::Entity::find()
        .filter(old_schema::category_record::Column::SyncTokenId.eq(sync_token.id))
        .one(params.db)
        .await
    {
        let mut updated_category_model: old_schema::category_record::ActiveModel =
            existing_category_model.into();
        updated_category_model.descriptor = ActiveValue::Set(category_delta.descriptor.to_owned());
        updated_category_model.name = ActiveValue::Set(category_delta.name.to_owned());
        updated_category_model
            .update(params.db)
            .await
            .map_err(|err| {
                InSigError::build("Failed to update existing category into CategoryRecord table")
                    .error_obj(err.into())
            })?;
    }

    Ok(sync_token)
}

/// Given a transient ID, this function will fetch the corresponding category record.
///
/// Returns an option for the category record found as the success variant
pub async fn get_category_ref(
    params: &SyncRecordParams<'_>,
    sync_token_ref: &client_types::SyncTokenRef,
) -> Result<Option<i32>, InSigError> {
    let mut resolved_token_id: Option<Uuid> = None;

    // If there is a token ID that the server should already have stored, then use that
    if let Some(token_id) = sync_token_ref.token_id {
        resolved_token_id = Some(token_id);
    }
    // If there is no server ID but there is a transient ID instead,
    // then use the constructed map to figure out if we have a category that was newly inserted
    else if sync_token_ref.token_id.is_none() {
        if let Some(transient_id) = &sync_token_ref.transient_id {
            resolved_token_id = params.record_ref_map.get(transient_id).copied();
        }
    }

    // We now expect that there is a token ID. Otherwise, we should inform the client something went wrong here
    let resolved_token_id = resolved_token_id.ok_or_else(|| {
        let token_ref_to_string = format!("{:#?}", sync_token_ref);
        let message_string = concat!(
            "This might happen due to the order of object deltas being processed incorrectly ",
            "(such as a category not yet being inserted before being used). Here is the ",
            "sync token reference that was passed to the server: \n"
        );
        return InSigError::build("Could not convert a sync token reference to a valid token_id.")
            .msg(format!("{} {}", message_string, token_ref_to_string));
    })?;

    // Returns Option<(CategoryRecord::Model, Option<SyncToken::Model>)>
    let result = old_schema::category_record::Entity::find()
        .find_also_related(old_schema::sync_token::Entity)
        .filter(old_schema::sync_token::Column::TokenId.eq(resolved_token_id.to_owned())) // TODO: implement a 'transient' ID
        .filter(old_schema::sync_token::Column::UserId.eq(params.user_id.to_owned()))
        .one(params.db)
        .await
        .map_err(|err| {
            InSigError::build("Failed to retrieve a category record from it's client ID ref")
                .error_obj(err.into())
        })?;

    if let Some((category_model, _sync_token_model)) = result {
        return Ok(Some(category_model.id));
    }

    Ok(None)
}

pub async fn get_updated_categories(
    params: &mut UpdatedRecordRequestParams<'_>,
) -> Result<(), Box<InSigError>> {
    // First get all the recipe records that the device is missing (aka should be sent)
    // Note to future self: We load the sync token in its entirety because we need to filter by SyncedByDeviceId and LastSyncedAt columns
    let categories_and_tokens = old_schema::category_record::Entity::find()
        .find_also_related(old_schema::sync_token::Entity)
        // Filter by user_id to make sure we're only sending this users data back to them
        //.filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
        // Filter any records that had been last synced by this device
        .filter(Condition::all().not().add(old_schema::sync_token::Column::SyncedByDeviceId.eq(params.device_state.id)))
        // filter any records where the last_synced_at column is before the device's last synced at time stamp
        .apply_if(params.device_state.last_synced_at, | query, v| {
            query.filter(old_schema::sync_token::Column::LastSyncedAt.gte(v))
        })
        .all(params.db)
        .await
        .map_err(
            InSigError::map_db_err(
                "Failed to query while attempting to find all category records that should be sent to the client"
            )
        )?;

    for (category_model, token_model) in categories_and_tokens {
        if let Some(sync_token) = token_model {
            // Add the category record to the list of things to send to the client
            let client_category_record =
                client_types::CategoryDelta::from_model(&category_model, sync_token);

            params.response_cache.add_category(client_category_record);
        }
    }

    Ok(())
}
