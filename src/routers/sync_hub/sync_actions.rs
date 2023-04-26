use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, QueryFilter,
};

use crate::{routers::user, schema, utils::insigerror::InSigError};

use super::sync_types;

struct SyncTransaction<'a> {
    user_id: String,
    db: &'a DatabaseConnection,
    new_sync_tokens: Vec<schema::sync_token::ActiveModel>,
    updated_sync_tokens: Vec<schema::sync_token::ActiveModel>,
}

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<String, Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    // Array of all the updated sync tokens to insert
    let mut sync_transaction = SyncTransaction {
        user_id: user_id,
        db: db,
        new_sync_tokens: Vec::new(),
        updated_sync_tokens: Vec::new(),
    };

    let start = std::time::Instant::now();
    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        process_category_delta(&mut sync_transaction, category_delta).await;
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        process_recipe_delta(recipe_delta, db);
    }
    let logic_duration = start.elapsed();

    let start = std::time::Instant::now();
    if !sync_transaction.new_sync_tokens.is_empty() {
        // Insert all the new sync tokens
        let _ = schema::sync_token::Entity::insert_many(sync_transaction.new_sync_tokens)
            .exec(db)
            .await
            .map_err(|err| {
                InSigError::build("Failed to insert new sync tokens into SyncToken table")
                    .error_obj(err.into())
            })?;
    }

    let insert_duration = start.elapsed();

    let start = std::time::Instant::now();
    for updated_token in sync_transaction.updated_sync_tokens.into_iter() {
        updated_token.update(db).await.map_err(|err| {
            InSigError::build("Failed to update existing sync tokens into SyncToken table")
                .error_obj(err.into())
        })?;
    }
    let update_duration = start.elapsed();

    Ok(format!(
        "\n{:#?}\n",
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
    sync_transaction: &mut SyncTransaction<'_>,
    category_delta: &sync_types::CategoryDelta,
) {
    // Create a new CategoryRecord and insert it into the database

    let sync_token = get_server_sync_token(sync_transaction, &category_delta.sync_token).await;
    // let t = new_sync_token.insert(db).await.map_err(|err| {
    //     InSigError::build("Failed to insert new category into CategoryRecord table")
    //         .error_obj(err.into())
    // })?;

    // Ok(())
}

fn process_recipe_delta(recipe_delta: &sync_types::RecipeDelta, db: &DatabaseConnection) {}

/// Given a client sync token, this function will either:
/// 1. Fetch the equivalent server sync token (if it already exists)
/// 2. Creates a new token
async fn get_server_sync_token(
    sync_transaction: &mut SyncTransaction<'_>,
    client_token: &sync_types::SyncToken,
) {
    if let Some(server_id) = client_token.server_id.clone() {
        // Query the database for an existing token based on the server token.
        // If it errors out, assume we need to create a token
        if let Ok(sync_token_model) = schema::sync_token::Entity::find()
            .filter(schema::sync_token::Column::ServerId.eq(server_id))
            .one(sync_transaction.db)
            .await
        {
            // If a record was returned, get the sync token
            if let Some(sync_token_model) = sync_token_model {
                let mut updated_sync_token: schema::sync_token::ActiveModel =
                    sync_token_model.into();
                updated_sync_token.last_synced_at = ActiveValue::Set(Default::default());
                updated_sync_token.last_updated_t = ActiveValue::Set(Default::default());
                sync_transaction
                    .updated_sync_tokens
                    .push(updated_sync_token);
                return;
            }
        }
    }

    // If there is no server_id attached, maybe the client just didn't update the server_id
    // In this case, we'll look for a user_id and client_id match
    if let Ok(sync_token_model) = schema::sync_token::Entity::find()
        .filter(schema::sync_token::Column::ClientId.eq(client_token.client_id))
        .filter(schema::sync_token::Column::UserId.eq(sync_transaction.user_id.to_owned()))
        .one(sync_transaction.db)
        .await
    {
        // If a record was returned, get the sync token
        if let Some(sync_token_model) = sync_token_model {
            let mut updated_sync_token: schema::sync_token::ActiveModel = sync_token_model.into();
            updated_sync_token.last_synced_at = ActiveValue::Set(Default::default());
            updated_sync_token.last_updated_t = ActiveValue::Set(Default::default());
            sync_transaction
                .updated_sync_tokens
                .push(updated_sync_token);
            return;
        }
    }

    // Otherwise, create a new record
    let new_sync_token = create_sync_token_from_client(&sync_transaction.user_id, client_token);
    sync_transaction.new_sync_tokens.push(new_sync_token);
}

/// When a sync token is created by the client, this function will handle creating the equivalent server-side sync token
fn create_sync_token_from_client(
    user_id: &String,
    client_token: &sync_types::SyncToken,
) -> schema::sync_token::ActiveModel {
    schema::sync_token::ActiveModel {
        id: Default::default(),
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
        last_updated_t: match client_token.last_updated_at.clone() {
            Some(timestamp) => ActiveValue::Set(timestamp),
            None => ActiveValue::NotSet,
        },
    }
}
