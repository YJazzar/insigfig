use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, ModelTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{schema::{self, device_sync_state}, utils::insigerror::InSigError};

use super::{client_types, response_types, sync_actions::CommonParams};



/// Given a client sync token, this function will either:
/// 1. Fetch the equivalent server sync token (if it already exists)
/// 2. Creates a new token
/// Returns: (<true when a new sync token was created>, <the sync token record>)
pub async fn update_server_sync_token(
    params: &CommonParams<'_>,
    client_token: &client_types::ClientSyncToken,
) -> Result<(bool, schema::sync_token::Model), InSigError> {
    if let Some(token_id) = client_token.id.token_id.clone() {
        // Query the database for an existing token based on the server token.
        // If it errors out, assume we need to create a token
        if let Some(sync_token_model) = schema::sync_token::Entity::find()
            .filter(schema::sync_token::Column::TokenId.eq(token_id))
            .filter(schema::sync_token::Column::UserId.eq(params.user_id.to_owned()))
            .one(params.db)
            .await
            .map_err(|err| {
                InSigError::build(
                    "Failed to retrieve a sync token record using the client reflection",
                )
                .error_obj(err.into())
            })?
        {
            // Attach the new timestamps as reported by the client
            let mut updated_sync_token: schema::sync_token::ActiveModel = sync_token_model.into();
            updated_sync_token.sync_status = ActiveValue::Set(client_token.sync_status.clone());
            updated_sync_token.soft_deleted_at = ActiveValue::Set(client_token.soft_deleted_at);
            updated_sync_token.hard_deleted_at = ActiveValue::Set(client_token.hard_deleted_at);
            updated_sync_token.last_updated_at = match client_token.last_updated_at {
                Some(updated_timestamp) => ActiveValue::Set(updated_timestamp),
                None => ActiveValue::Set(chrono::Utc::now().into()),
            };

            // Update the existing record
            let new_model = insert_or_update_sync_token(params, updated_sync_token, true).await?;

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
    let new_sync_token = create_sync_token_from_client(&params.user_id, client_token);
    let new_model = insert_or_update_sync_token(params, new_sync_token, false).await?;
    return Ok((true, new_model));
}

/// When a sync token is created by the client, this function will handle creating the equivalent server-side sync token
fn create_sync_token_from_client(
    user_id: &String,
    client_token: &client_types::ClientSyncToken,
) -> schema::sync_token::ActiveModel {
    schema::sync_token::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_string()),
        token_id: ActiveValue::Set(Uuid::new_v4()),
        synced_by_device_id: ActiveValue::Set(None),
        sync_status: ActiveValue::Set(client_token.sync_status.clone()),
        created_at: ActiveValue::Set(client_token.created_at.clone()),
        soft_deleted_at: ActiveValue::Set(client_token.soft_deleted_at.clone()),
        hard_deleted_at: ActiveValue::Set(client_token.hard_deleted_at.clone()),
        last_synced_at: match client_token.last_synced_at.clone() {
            Some(timestamp) => ActiveValue::Set(timestamp),
            None => ActiveValue::NotSet,
        },
        last_updated_at: match client_token.last_updated_at.clone() {
            Some(timestamp) => ActiveValue::Set(timestamp),
            None => ActiveValue::NotSet,
        },
    }
}


async fn insert_or_update_sync_token(
    params: &CommonParams<'_>,
    mut token: schema::sync_token::ActiveModel,
    is_update: bool,
) -> Result<schema::sync_token::Model, InSigError> {
    token.last_synced_at = ActiveValue::Set(chrono::Utc::now().into());
    token.synced_by_device_id = ActiveValue::Set(Some(params.device_id));

    if is_update {
        return token.update(params.db).await.map_err(|err| {
            InSigError::build("Failed to update existing sync token into SyncToken table")
                .error_obj(err.into())
        });
    }

    token.insert(params.db).await.map_err(|err| {
        InSigError::build("Failed to insert new sync token into SyncToken table")
            .error_obj(err.into())
    })
}
