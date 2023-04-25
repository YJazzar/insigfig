use actix_web::web::{self};
use sea_orm::{ActiveValue, DatabaseConnection, EntityTrait};

use crate::{schema, utils::insigerror::InSigError};

use super::sync_types;

pub async fn sync_records(
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<(), Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    let mut new_models: Vec<schema::sync_token::ActiveModel> = Vec::new();

    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        new_models.push(process_category_delta(category_delta, db).await);
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        process_recipe_delta(recipe_delta, db);
    }

    let _ = schema::sync_token::Entity::insert_many(new_models)
        .exec(db)
        .await
        .map_err(|err| {
            InSigError::build("Failed to insert new category into CategoryRecord table")
                .error_obj(err.into())
        })?;

    Ok(())
}

async fn process_category_delta(
    category_delta: &sync_types::CategoryDelta,
    db: &DatabaseConnection,
) -> schema::sync_token::ActiveModel {
    // Create a new CategoryRecord and insert it into the database

    let client_sync_token = &category_delta.sync_token;

    let new_sync_token = schema::sync_token::ActiveModel {
        id: Default::default(),
        server_id: Default::default(),
        client_id: ActiveValue::Set(client_sync_token.client_id.clone()),
        sync_status: ActiveValue::Set(client_sync_token.sync_status.clone()),
        created_at: ActiveValue::Set(client_sync_token.created_at.clone()),
        deleted_at: ActiveValue::Set(client_sync_token.deleted_at.clone()),
        last_synced_at: match client_sync_token.last_synced_at.clone() {
            Some(timestamp) => ActiveValue::Set(timestamp),
            None => ActiveValue::NotSet,
        },
        last_updated_t: match client_sync_token.last_updated_at.clone() {
            Some(timestamp) => ActiveValue::Set(timestamp),
            None => ActiveValue::NotSet,
        },
    };
    new_sync_token
    // let t = new_sync_token.insert(db).await.map_err(|err| {
    //     InSigError::build("Failed to insert new category into CategoryRecord table")
    //         .error_obj(err.into())
    // })?;

    // Ok(())
}

fn process_recipe_delta(recipe_delta: &sync_types::RecipeDelta, db: &DatabaseConnection) {}
