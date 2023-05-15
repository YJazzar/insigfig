use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, ModelTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{
    routers::sync_hub::sync_types::SyncPacketReply, schema, utils::insigerror::InSigError,
};

use super::sync_types::{self, DeviceSyncState};

struct CommonParams<'a> {
    user_id: String,
    db: &'a DatabaseConnection,
}

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<sync_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<SyncPacketReply, Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    // Array of all the updated sync tokens to insert
    let params = CommonParams {
        user_id: user_id,
        db: db,
    };

    // Create the struct to hold the response payload
    let device_start = std::time::Instant::now();
    let mut reply = SyncPacketReply {
        device_sync_state: process_device_sync_state(&params, &sync_packet.device_sync_state).await?.into(),
        sync_tokens: Vec::new(),
        perf: None,
    };
    let device_duration = device_start.elapsed();

    let start_category = std::time::Instant::now();
    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        let new_sync_token = process_category_delta(&params, category_delta).await?;
        reply.sync_tokens.push(new_sync_token.into());
    }
    let category_duration = start_category.elapsed();

    let start_recipe = std::time::Instant::now();
    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        let new_sync_token = process_recipe_delta(&params, recipe_delta).await?;
        reply.sync_tokens.push(new_sync_token.into());
    }
    let recipe_duration = start_recipe.elapsed();

    reply.perf = Some(sync_types::TimedResponse {
        recipe_duration: recipe_duration,
        category_duration: category_duration,
        device_duration: device_duration,
    });

    Ok(reply)
}

async fn process_device_sync_state(
    params: &CommonParams<'_>,
    device_sync_state: &DeviceSyncState,
) -> Result<schema::device_sync_state::Model, InSigError> {
    let fetched_device_state = get_device_state(
        params,
        device_sync_state.client_device_id,
        device_sync_state.server_device_id,
    )
    .await?;

    if let Some(fetched_device_state) = fetched_device_state {
        let mut updated_device_state: schema::device_sync_state::ActiveModel =
            fetched_device_state.into();
        updated_device_state.last_synced_at = ActiveValue::Set(chrono::Utc::now().into());

        return updated_device_state.update(params.db).await.map_err(|err| {
            InSigError::build("Failed to update device sync state into DeviceSyncState table")
                .error_obj(err.into())
        });
    }

    // If we reached this point, then we can assume that we could not find the correct device sync state record and we should instead create our own
    let new_device = create_device_sync_state_from_client(
        &params.user_id,
        device_sync_state.client_device_id.to_owned(),
    );
    new_device.insert(params.db).await.map_err(|err| {
        InSigError::build("Failed to insert device sync state into DeviceSyncState table")
            .error_obj(err.into())
    })
}

/// Returns the device state record
async fn get_device_state(
    params: &CommonParams<'_>,
    client_device_id: Uuid,
    server_device_id: Option<Uuid>,
) -> Result<Option<schema::device_sync_state::Model>, InSigError> {
    // If there is a server ID defined, then use it in the query
    if let Some(server_device_id) = server_device_id {
        if let Some(device_sync_state) = schema::device_sync_state::Entity::find()
            .filter(schema::device_sync_state::Column::ServerDeviceId.eq(server_device_id))
            .filter(schema::device_sync_state::Column::ClientDeviceId.eq(client_device_id))
            .filter(schema::device_sync_state::Column::UserId.eq(params.user_id.to_owned()))
            .one(params.db)
            .await
            .map_err(|err| {
                InSigError::build(
                    "Failed to fetch a device sync state record based on the client and server IDs",
                )
                .error_obj(err.into())
            })?
        {
            return Ok(Some(device_sync_state));
        }
    }

    // Otherwise, try to get it just based off of the client ID
    let mut possible_records = schema::device_sync_state::Entity::find()
        .filter(schema::device_sync_state::Column::ClientDeviceId.eq(client_device_id))
        .filter(schema::device_sync_state::Column::UserId.eq(params.user_id.to_owned()))
        .all(params.db)
        .await
        .map_err(|err| {
            InSigError::build(
                "Failed to fetch a device sync state record based on the client ID (no server ID was used in the query)",
            )
            .error_obj(err.into())
        })?;

    // Make sure we found only one match
    if possible_records.len() == 1 {
        if let Some(record) = possible_records.pop() {
            return Ok(Some(record));
        }
    }

    // If all else fails, return None so that the callee can create a new device records
    return Ok(None);
}

async fn process_category_delta(
    params: &CommonParams<'_>,
    category_delta: &sync_types::CategoryDelta,
) -> Result<schema::sync_token::Model, InSigError> {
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

async fn process_recipe_delta(
    params: &CommonParams<'_>,
    recipe_delta: &sync_types::RecipeDelta,
) -> Result<schema::sync_token::Model, InSigError> {
    // Based on whether there was a new token created,
    // we'll either insert a new record, up find and update the existing one
    let (is_new_recipe, sync_token) =
        update_server_sync_token(params, &recipe_delta.sync_token).await?;

    // If this is an update, and not a new recipe, delete the old recipe
    if !is_new_recipe {
        delete_old_recipe(params, &sync_token).await?;
    }

    // Create the new recipe records
    create_new_recipe(params, recipe_delta, &sync_token).await?;

    Ok(sync_token)
}

/// Given the sync token attached to an existing recipe, this function will delete it
/// to allow for the updated version of the recipe to be saved
async fn delete_old_recipe(
    params: &CommonParams<'_>,
    sync_token: &schema::sync_token::Model,
) -> Result<(), InSigError> {
    // Delete the old recipe. We'll rely on the database to properly cascade delete:
    // - RecipeSections
    // - RecipeSteps
    // - RecipeIngredients

    // This statement returns: Option<(RecipeRecord::Model, Option<SyncToken::Model>)>
    let result = schema::recipe_record::Entity::find()
        .find_also_related(schema::sync_token::Entity)
        .filter(schema::sync_token::Column::Id.eq(sync_token.id))
        .filter(schema::sync_token::Column::UserId.eq(params.user_id.to_owned()))
        .one(params.db)
        .await
        .map_err(|err| {
            InSigError::build("Failed to retrieve an existing recipe record during an update")
                .error_obj(err.into())
        })?;

    if let Some((recipe_model, _sync_token_model)) = result {
        recipe_model.delete(params.db).await.map_err(|err| {
            InSigError::build("Failed to delete an old recipe record during an update")
                .error_obj(err.into())
        })?;
    }

    Ok(())
}

async fn create_new_recipe(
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
            // Convert index from a usize to an i32
            let index = index.try_into().map_err(|err: std::num::TryFromIntError| {
                InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the ingredients in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
            })?;
            let category_ref = get_category_ref(params, ingredient.category).await?;

            _ = schema::recipe_ingredient::ActiveModel {
                id: ActiveValue::NotSet,
                recipe_id: ActiveValue::Set(recipe_id),
                user_id: ActiveValue::Set(params.user_id.to_owned()),
                index: ActiveValue::Set(index),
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

    // Step 3: Create all the RecipeSections
    if let Some(sections_arr) = &new_recipe_data.sections {
        for (section_index, section) in sections_arr.iter().enumerate() {
            // Convert index from a usize to an i32
            let section_index = section_index.try_into().map_err(|err: std::num::TryFromIntError| {
                InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the sections in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
            })?;

            // Insert the new section record
            let recipe_section = schema::recipe_section::ActiveModel {
                id: ActiveValue::NotSet,
                recipe_id: ActiveValue::Set(recipe_id),
                index: ActiveValue::Set(section_index),
                title: ActiveValue::Set(section.title.to_owned()),
            }
            .insert(params.db)
            .await
            .map_err(|err| {
                InSigError::build(format!(
                    "Failed to insert a new recipe section record at section index: {}",
                    section_index
                ))
                .error_obj(err.into())
            })?;

            // For each step in the section, create a new step record:
            for (step_index, step) in section.steps.iter().enumerate() {
                // Convert index from a usize to an i32
                let step_index = step_index.try_into().map_err(|err: std::num::TryFromIntError| {
                InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the steps in a recipe section. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
            })?;
                _ = schema::recipe_step::ActiveModel {
                    id: ActiveValue::NotSet,
                    recipe_id: ActiveValue::Set(recipe_id),
                    recipe_section_id: ActiveValue::Set(recipe_section.id),
                    index: ActiveValue::Set(step_index),
                    instruction: ActiveValue::Set(step.instruction.to_owned()),
                }
                .insert(params.db)
                .await
                .map_err(|err| {
                    InSigError::build(format!(
                        "Failed to insert a new recipe step record at section index: {} and step index: {}",
                        section_index, step_index
                    ))
                    .error_obj(err.into())
                })?;
            }
        }
    }

    Ok(())
}

/// Given the clientID of the sync token, this function will fetch the corresponding category record.
///
/// Returns an option for the category record found as the success variant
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
                updated_sync_token.last_synced_at = ActiveValue::Set(chrono::Utc::now().into());
                updated_sync_token.last_updated_at = match client_token.last_updated_at {
                    Some(updated_timestamp) => ActiveValue::Set(updated_timestamp),
                    None => ActiveValue::NotSet,
                };
                updated_sync_token.soft_deleted_at = ActiveValue::Set(client_token.soft_deleted_at);
                updated_sync_token.hard_deleted_at = ActiveValue::Set(client_token.hard_deleted_at);

                // Update the existing record
                let new_model =
                    insert_or_update_sync_token(params, updated_sync_token, true).await?;

                println!(
                    "updating serverID token {:#?} to the timestamp {:#?}",
                    new_model.server_id, new_model.last_synced_at
                );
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
            updated_sync_token.last_synced_at = ActiveValue::Set(chrono::Utc::now().into());
            updated_sync_token.last_updated_at = match client_token.last_updated_at {
                Some(updated_timestamp) => ActiveValue::Set(updated_timestamp),
                None => ActiveValue::NotSet,
            };
            updated_sync_token.soft_deleted_at = ActiveValue::Set(client_token.soft_deleted_at);
            updated_sync_token.hard_deleted_at = ActiveValue::Set(client_token.hard_deleted_at);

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
        server_id: ActiveValue::Set(Uuid::new_v4()),
        client_id: ActiveValue::Set(client_token.client_id.clone()),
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

fn create_device_sync_state_from_client(
    user_id: &String,
    client_device_id: Uuid,
) -> schema::device_sync_state::ActiveModel {
    schema::device_sync_state::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_string()),
        server_device_id: ActiveValue::Set(Uuid::new_v4()),
        client_device_id: ActiveValue::Set(client_device_id),
        last_synced_at: ActiveValue::Set(chrono::Utc::now().into()),
        created_at: ActiveValue::Set(chrono::Utc::now().into()),
    }
}

async fn insert_or_update_sync_token(
    params: &CommonParams<'_>,
    mut token: schema::sync_token::ActiveModel,
    is_update: bool,
) -> Result<schema::sync_token::Model, InSigError> {
    token.last_synced_at = ActiveValue::Set(chrono::Utc::now().into());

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
