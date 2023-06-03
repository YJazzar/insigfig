use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, ModelTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{schema::{self}, utils::insigerror::InSigError};

use super::{client_types, sync_actions::CommonParams, sync_token_actions};


pub async fn process_category_delta(
    params: &CommonParams<'_>,
    category_delta: &client_types::CategoryDelta,
) -> Result<schema::sync_token::Model, InSigError> {
    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_category, sync_token) =
        sync_token_actions::update_server_sync_token(params, &category_delta.sync_token).await?;

    // If this is a new category record, then it's easy...
    // We just gotta create a new record for it
    if is_new_category {
        let new_category = schema::category_record::ActiveModel {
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
    if let Ok(Some(existing_category_model)) = schema::category_record::Entity::find()
        .filter(schema::category_record::Column::SyncTokenId.eq(sync_token.id))
        .one(params.db)
        .await
    {
        let mut updated_category_model: schema::category_record::ActiveModel =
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
    params: &CommonParams<'_>,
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
    let result = schema::category_record::Entity::find()
        .find_also_related(schema::sync_token::Entity)
        .filter(schema::sync_token::Column::TokenId.eq(resolved_token_id.to_owned())) // TODO: implement a 'transient' ID
        .filter(schema::sync_token::Column::UserId.eq(params.user_id.to_owned()))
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
