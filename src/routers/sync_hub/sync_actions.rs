use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, QueryFilter,
};

use crate::{schema, utils::insigerror::InSigError};

use super::sync_types;

struct CommonParams<'a> {
    user_id: String,
    db: &'a DatabaseConnection,
}

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<String, Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    // Array of all the updated sync tokens to insert
    let params = CommonParams {
        user_id: user_id,
        db: db,
    };

    let start = std::time::Instant::now();
    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        process_category_delta(&params, category_delta).await?;
    }

    // add/update recipe records based on the recipe deltas
    // for recipe_delta in sync_packet.recipe_deltas.iter() {
    //     process_recipe_delta(recipe_delta, db);
    // }
    let logic_duration = start.elapsed();

    let start = std::time::Instant::now();
    // if !sync_transaction.new_sync_tokens.is_empty() {
    //     // Insert all the new sync tokens
    //     let _ = schema::sync_token::Entity::insert_many(sync_transaction.new_sync_tokens)
    //         .exec(db)
    //         .await
    //         .map_err(|err| {
    //             InSigError::build("Failed to insert new sync tokens into SyncToken table")
    //                 .error_obj(err.into())
    //         })?;
    // }

    let insert_duration = start.elapsed();

    let start = std::time::Instant::now();
    // for updated_token in sync_transaction.updated_sync_tokens.into_iter() {
    //     updated_token.update(db).await.map_err(|err| {
    //         InSigError::build("Failed to update existing sync tokens into SyncToken table")
    //             .error_obj(err.into())
    //     })?;
    // }
    let update_duration = start.elapsed();

    Ok(format!(
        "{:?}",
        TimedResponse {
            update: update_duration,
            insert: insert_duration,
            logic: logic_duration
        }
    ))
}

#[derive(Debug)]
struct TimedResponse {
    insert: std::time::Duration,
    update: std::time::Duration,
    logic: std::time::Duration,
}

async fn process_category_delta(
    params: &CommonParams<'_>,
    category_delta: &sync_types::CategoryDelta,
) -> Result<(), InSigError> {
    // Based on whether there was a new token created, we'll either insert a new record, up find and update the existing one
    let (is_new_category, sync_token) =
        update_server_sync_token(params, &category_delta.sync_token).await?;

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

        return Ok(());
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

    Ok(())
}

fn process_recipe_delta(recipe_delta: &sync_types::RecipeDelta, db: &DatabaseConnection) {}

/// Given a client sync token, this function will either:
/// 1. Fetch the equivalent server sync token (if it already exists)
/// 2. Creates a new token
/// Returns: (<true when a new sync token was created>, <the sync token record>)
async fn update_server_sync_token(
    params: &CommonParams<'_>,
    client_token: &sync_types::SyncToken,
) -> Result<(bool, schema::sync_token::Model), InSigError> {
    if let Some(server_id) = client_token.server_id.clone() {
        // Query the database for an existing token based on the server token.
        // If it errors out, assume we need to create a token
        if let Ok(sync_token_model) = schema::sync_token::Entity::find()
            .filter(schema::sync_token::Column::ServerId.eq(server_id))
            .one(params.db)
            .await
        {
            // If a record was returned, get the sync token
            if let Some(sync_token_model) = sync_token_model {
                let mut updated_sync_token: schema::sync_token::ActiveModel =
                    sync_token_model.into();
                updated_sync_token.last_synced_at = ActiveValue::Set(Default::default());
                updated_sync_token.last_updated_at = ActiveValue::Set(
                    client_token
                        .last_updated_at
                        .unwrap_or_else(|| Default::default()),
                );

                // Update the existing record
                let new_model =
                    insert_or_update_sync_token(params, updated_sync_token, true).await?;
                return Ok((false, new_model));
            }
        }
    }

    // If there is no server_id attached, maybe the client just didn't update the server_id
    // In this case, we'll look for a user_id and client_id match
    if let Ok(sync_token_model) = schema::sync_token::Entity::find()
        .filter(schema::sync_token::Column::ClientId.eq(client_token.client_id))
        .filter(schema::sync_token::Column::UserId.eq(params.user_id.to_owned()))
        .one(params.db)
        .await
    {
        // If a record was returned, get the sync token
        if let Some(sync_token_model) = sync_token_model {
            let mut updated_sync_token: schema::sync_token::ActiveModel = sync_token_model.into();
            updated_sync_token.last_synced_at = ActiveValue::Set(Default::default());
            updated_sync_token.last_updated_at = ActiveValue::Set(
                client_token
                    .last_updated_at
                    .unwrap_or_else(|| Default::default()),
            );
            // Update the existing record
            let new_model = insert_or_update_sync_token(params, updated_sync_token, true).await?;
            return Ok((false, new_model));
        }
    }

    // Otherwise, create a new record
    let new_sync_token = create_sync_token_from_client(&params.user_id, client_token);
    let new_model = insert_or_update_sync_token(params, new_sync_token, false).await?;
    return Ok((true, new_model));
}

/// When a sync token is created by the client, this function will handle creating the equivalent server-side sync token
fn create_sync_token_from_client(
    user_id: &String,
    client_token: &sync_types::SyncToken,
) -> schema::sync_token::ActiveModel {
    schema::sync_token::ActiveModel {
        id:  ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_string()),
        server_id: ActiveValue::Set(uuid::Uuid::new_v4()),
        client_id: ActiveValue::Set(client_token.client_id.clone()),
        sync_status: ActiveValue::Set(client_token.sync_status.clone()),
        created_at: ActiveValue::Set(client_token.created_at.clone()),
        deleted_at: ActiveValue::Set(client_token.deleted_at.clone()),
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
    token: schema::sync_token::ActiveModel,
    is_update: bool,
) -> Result<schema::sync_token::Model, InSigError> {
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
