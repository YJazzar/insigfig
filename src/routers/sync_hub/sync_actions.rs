use std::collections::HashMap;

use actix_web::web::{self};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, ModelTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{schema::{self, device_sync_state}, utils::insigerror::InSigError};

use super::{client_types, response_types};

struct CommonParams<'a> {
    user_id: String,
    device_id: i32,
    db: &'a DatabaseConnection,
    record_ref_map: HashMap<String, Uuid>,
}

pub async fn sync_records(
    user_id: String,
    sync_packet: web::Json<client_types::SyncPacket>,
    db: &DatabaseConnection,
) -> Result<response_types::SyncPacketReply, Box<InSigError>> {
    println!("The record: {:#?}", sync_packet);

    // TODO: figure this stuff out too
    // let device_state =
    //     get_or_create_device_sync_state(&user_id, db, &sync_packet.device_sync_state).await?;

    let mut device_state = get_device_state(&user_id, &db, &sync_packet.device_sync_state).await?;
    if device_state.is_none() {
        device_state = Some(get_or_create_device_sync_state(&user_id, db, &sync_packet.device_sync_state).await?);
    }
    let device_state = device_state.unwrap();
    
    // Array of all the updated sync tokens to insert
    let mut params = CommonParams {
        user_id: user_id,
        device_id: device_state.id,
        db: db,
        record_ref_map: HashMap::new(),
    };

    // Create the struct to hold the response payload
    let mut reply = response_types::SyncPacketReply {
        device_sync_state: device_state.into(),
        sync_tokens: Vec::new(),
        perf: None,
    };

    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        let new_sync_token = process_category_delta(&params, category_delta).await?;
        insert_into_map(&mut params, &category_delta.sync_token, &new_sync_token);
        reply.sync_tokens.push(client_types::ClientSyncToken::from_model(
                &new_sync_token,
                category_delta.sync_token.id.transient_id.to_owned(),
            ));
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        let new_sync_token = process_recipe_delta(&params, recipe_delta).await?;
        insert_into_map(&mut params, &recipe_delta.sync_token, &new_sync_token);
        reply.sync_tokens.push(client_types::ClientSyncToken::from_model(
            &new_sync_token,
            recipe_delta.sync_token.id.transient_id.to_owned(),
        ));
    }

    // reply.perf = Some(ResponseTypes::TimedResponse {
    //     recipe_duration: recipe_duration,    
    //     category_duration: category_duration,
    //     device_duration: device_duration,
    // });

    Ok(reply)
}

fn insert_into_map(
    params: &mut CommonParams,
    client_token: &client_types::ClientSyncToken,
    token: &schema::sync_token::Model,
) {
    if let Some(transient_id) = &client_token.id.transient_id {
        params
            .record_ref_map
            .insert(transient_id.to_owned(), token.token_id);
    }
}

async fn get_or_create_device_sync_state(
    user_id: &String,
    db: &DatabaseConnection,
    device_sync_state: &client_types::ClientDeviceSyncState,
) -> Result<schema::device_sync_state::Model, InSigError> {
    let fetched_device_state = get_device_state(user_id, db, device_sync_state).await?;

    if let Some(fetched_device_state) = fetched_device_state {
        return Ok(fetched_device_state);
    }

    // If we reached this point, then we can assume that we could not find the correct device sync state record and we should instead create our own
    let new_device = create_device_sync_state_from_client(&user_id, device_sync_state);
    new_device.insert(db).await.map_err(|err| {
        InSigError::build("Failed to insert device sync state into DeviceSyncState table")
            .error_obj(err.into())
    })
}

/// Returns the device state record
async fn get_device_state(
    user_id: &String,
    db: &DatabaseConnection,
    device_state: &client_types::ClientDeviceSyncState,
) -> Result<Option<schema::device_sync_state::Model>, InSigError> {
    // If there is a server ID defined, then use it in the query
    if let Some(server_device_id) = device_state.server_device_id {
        if let Some(device_sync_state) = schema::device_sync_state::Entity::find()
            .filter(schema::device_sync_state::Column::ServerDeviceId.eq(server_device_id))
            .filter(schema::device_sync_state::Column::UserId.eq(user_id.to_owned()))
            .one(db)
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

    // Otherwise, return None so that the callee can create a new device records
    return Ok(None);
}

async fn process_category_delta(
    params: &CommonParams<'_>,
    category_delta: &client_types::CategoryDelta,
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
    recipe_delta: &client_types::RecipeDelta,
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
    new_recipe_data: &client_types::RecipeDelta,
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
        category_ref: match &new_recipe_data.category {
            Some(category_transient_ref) => {
                ActiveValue::Set(get_category_ref(params, category_transient_ref).await?)
            }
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
            let category_ref = get_category_ref(params, &ingredient.category).await?;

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

/// Given a transient ID, this function will fetch the corresponding category record.
///
/// Returns an option for the category record found as the success variant
async fn get_category_ref(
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

/// Given a client sync token, this function will either:
/// 1. Fetch the equivalent server sync token (if it already exists)
/// 2. Creates a new token
/// Returns: (<true when a new sync token was created>, <the sync token record>)
async fn update_server_sync_token(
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

fn create_device_sync_state_from_client(
    user_id: &String,
    device_sync_state: &client_types::ClientDeviceSyncState,
) -> schema::device_sync_state::ActiveModel {
    schema::device_sync_state::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_string()),
        server_device_id: ActiveValue::Set(Uuid::new_v4()),
        client_device_id: ActiveValue::Set(device_sync_state.client_device_id),
        last_synced_at: ActiveValue::Set(None),
        created_at: ActiveValue::Set(chrono::Utc::now().into()),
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
