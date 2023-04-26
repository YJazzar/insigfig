use std::str::FromStr;

use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, QueryFilter,
};

use crate::{schema, utils::insigerror::InSigError};

use super::sync_types::{self, Ingredient};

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
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        process_recipe_delta(&params, recipe_delta).await?;
    }
    let logic_duration = start.elapsed();

    let start = std::time::Instant::now();
    let insert_duration = start.elapsed();

    let start = std::time::Instant::now();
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

async fn process_recipe_delta(
    params: &CommonParams<'_>,
    recipe_delta: &sync_types::RecipeDelta,
) -> Result<(), InSigError> {
    // Based on whether there was a new token created,
    // we'll either insert a new record, up find and update the existing one
    let (is_new_recipe, sync_token) =
        update_server_sync_token(params, &recipe_delta.sync_token).await?;

    if is_new_recipe {
        create_recipe(params, recipe_delta, &sync_token).await?;
    }

    Ok(())
}

async fn create_recipe(
    params: &CommonParams<'_>,
    new_recipe_data: &sync_types::RecipeDelta,
    sync_token: &schema::sync_token::Model,
) -> Result<(), InSigError> {
    // Plan is to create the records in this order to make sure all FK are valid:
    // 1. RecipeRecord
    // 2. RecipeIngredients[]
    // 3. RecipeSections[]
    //     3a. RecipeStep[]

    // Step 1: Create and insert the RecipeRecord and get the ID
    let recipe_id = schema::recipe_record::ActiveModel {
        id: ActiveValue::NotSet,
        sync_token_id: ActiveValue::Set(sync_token.id),
        user_id: ActiveValue::Set(params.user_id.to_owned()),
        title: ActiveValue::Set(new_recipe_data.title.to_owned()),
        category_ref: match new_recipe_data.category.to_owned() {
            Some(category_ref) => ActiveValue::Set(get_category_ref(params, category_ref).await?),
            None => ActiveValue::NotSet,
        },
    }
    .insert(params.db)
    .await
    .map_err(|err| InSigError::build("Failed to insert a new recipe record").error_obj(err.into()))?
    .id;

    // Step 2: Create all the ingredients
    if let Some(ingredient_arr) = &new_recipe_data.ingredients {
        for (index, ingredient) in ingredient_arr.iter().enumerate() {
            let index_2 = index.try_into().map_err(|err: std::num::TryFromIntError| {
                InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the ingredients in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
            })?;
            let category_ref = get_category_ref(params, ingredient.category).await?;

            _ = schema::recipe_ingredient::ActiveModel {
                id: ActiveValue::NotSet,
                recipe_id: ActiveValue::Set(recipe_id),
                user_id: ActiveValue::Set(params.user_id.to_owned()),
                index: ActiveValue::Set(index_2),
                amount: ActiveValue::Set(Some(ingredient.amount.to_owned())),
                category_ref: ActiveValue::Set(category_ref),
            }
            .insert(params.db)
            .await
            .map_err(|err| {
                InSigError::build("Failed to insert a new recipe record").error_obj(err.into())
            })?
        }
    }

    Ok(())
}

async fn get_category_ref(
    params: &CommonParams<'_>,
    client_id: uuid::Uuid,
) -> Result<Option<i32>, InSigError> {
    // Returns Option<(CategoryRecord::Model, Option<SyncToken::Model>)>
    let result = schema::category_record::Entity::find()
        .find_also_related(schema::sync_token::Entity)
        .filter(schema::sync_token::Column::ClientId.eq(client_id))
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
                updated_sync_token.last_synced_at = ActiveValue::Set(
                    chrono::Utc::now().with_timezone(&chrono::FixedOffset::east(0)),
                );
                updated_sync_token.last_updated_at = match client_token.last_updated_at {
                    Some(updated_timestamp) => ActiveValue::Set(updated_timestamp),
                    None => ActiveValue::NotSet,
                };
                updated_sync_token.deleted_at = ActiveValue::Set(client_token.deleted_at);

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
            updated_sync_token.last_synced_at =
                ActiveValue::Set(chrono::Utc::now().with_timezone(&chrono::FixedOffset::east(0)));
            updated_sync_token.last_updated_at = match client_token.last_updated_at {
                Some(updated_timestamp) => ActiveValue::Set(updated_timestamp),
                None => ActiveValue::NotSet,
            };
            updated_sync_token.deleted_at = ActiveValue::Set(client_token.deleted_at);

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
        id: ActiveValue::NotSet,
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
