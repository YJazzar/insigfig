use crate::file_server::asset_descriptor::AssetDescriptor;
use crate::routers::sync_hub::client_types::AssetDelta;
use crate::{
    schema::{
        recipe_ingredient::RecipeIngredient, recipe_section::RecipeSection, sync_token::SyncToken,
    },
    utils::insigerror::InSigError,
};

use super::{
    asset_actions, category_actions,
    client_types::{self, CategoryDelta, ClientSyncToken, RecipeDelta},
    sync_token_actions,
    sync_types::{SyncRecordParams, UpdatedRecordRequestParams},
};

pub async fn process_recipe_delta(
    params: &mut SyncRecordParams<'_>,
    recipe_delta: &client_types::RecipeDelta,
) -> Result<SyncToken, InSigError> {
    // Based on whether there was a new token created,
    // we'll either insert a new record, up find and update the existing one
    let (is_new_recipe, sync_token) =
        sync_token_actions::get_or_update_server_sync_token(params, &recipe_delta.sync_token)
            .await?;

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
    params: &mut SyncRecordParams<'_>,
    sync_token: &SyncToken,
) -> Result<(), InSigError> {
    // Delete the old recipe. We'll rely on the database to properly cascade delete:
    // - RecipeSections
    // - RecipeSteps
    // - RecipeIngredients
    // TODO: Add unit tests for the cascade deletion
    let old_recipe =  sqlx::query!("
        SELECT insigfig.\"RecipeRecord\".id
        FROM insigfig.\"RecipeRecord\"
        INNER JOIN insigfig.\"SyncToken\" ON insigfig.\"RecipeRecord\".sync_token_id = insigfig.\"SyncToken\".id
        WHERE insigfig.\"SyncToken\".token_id = $1 AND insigfig.\"SyncToken\".user_id = $2;",
        sync_token.token_id,
        params.user_id
        )
    .fetch_one(params.db.as_mut())
    .await
    .map_err(
        InSigError::map_db_err("Failed to fetch the previous recipe_id during an update", None)
    )?;

    _ = sqlx::query!(
        "DELETE FROM insigfig.\"RecipeAssetLink\" WHERE recipe_id = $1;",
        old_recipe.id,
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to delete an old recipe record during an update",
        None,
    ))?;

    _ = sqlx::query!(
        "DELETE FROM insigfig.\"RecipeIngredient\" WHERE recipe_id = $1;",
        old_recipe.id,
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to delete an old recipe record during an update",
        None,
    ))?;

    _ = sqlx::query!(
        "DELETE FROM insigfig.\"RecipeSection\" WHERE recipe_id = $1;",
        old_recipe.id,
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to delete an old recipe record during an update",
        None,
    ))?;


    _ = sqlx::query!(
        "DELETE FROM insigfig.\"RecipeRecord\" WHERE id = $1;",
        old_recipe.id,
    )
    .execute(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to delete an old recipe record during an update",
        None,
    ))?;

    Ok(())
}

async fn create_new_recipe(
    params: &mut SyncRecordParams<'_>,
    new_recipe_data: &client_types::RecipeDelta,
    sync_token: &SyncToken,
) -> Result<(), InSigError> {
    // Plan is to create the records in this order to make sure all FK are valid:
    // 1. RecipeRecord
    // 2. RecipeAssetLink
    // 3. RecipeIngredients[]
    // 4. RecipeSections[]
    //     3a. RecipeStep[]

    // Step 1: Create and insert the RecipeRecord and get the ID
    let recipe_category_id = match &new_recipe_data.category {
        Some(category_sync_token_ref) => {
            Some(category_actions::get_category_id(params, category_sync_token_ref).await?)
        }
        None => None,
    };

    let recipe_thumbnail_id = match &new_recipe_data.thumbnail {
        Some(thumbnail_token) => asset_actions::get_asset_id(params, &thumbnail_token).await?,
        None => None,
    };

    let recipe_id = sqlx::query!(
        "INSERT INTO insigfig.\"RecipeRecord\" (sync_token_id, user_id, title, category_ref, thumbnail_ref)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING id",
        sync_token.id,
        params.user_id,
        new_recipe_data.title,
        recipe_category_id,
        recipe_thumbnail_id
    )
    .fetch_one(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to insert a new recipe record",
        None,
    ))?
    .id;

    // Step 2: Create all the RecipeAssetLink records
    for asset_to_insert in new_recipe_data.assets.iter() {
        let asset_id = asset_actions::get_asset_id(params, asset_to_insert).await?;

        let recipe_id = sqlx::query!(
            "INSERT INTO insigfig.\"RecipeAssetLink\" (recipe_id, asset_id) \
            VALUES ($1, $2) \
            RETURNING id",
            recipe_id,
            asset_id
        )
        .fetch_one(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Failed to insert a new recipe record",
            None,
        ))?
        .id;
    }

    // Step 3: Create all the ingredients
    let ingredient_arr = &new_recipe_data.ingredients;
    for (index, ingredient) in ingredient_arr.iter().enumerate() {
        // Convert index from a usize to an i32
        let index = i32::try_from(index).map_err(|err: std::num::TryFromIntError| {
            InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the ingredients in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
        })?;
        let category_ref = category_actions::get_category_id(params, &ingredient.category).await?;

        let _temp_result = sqlx::query!(
                "INSERT INTO insigfig.\"RecipeIngredient\" (recipe_id, user_id, index, amount, category_ref)
                VALUES ($1, $2, $3, $4, $5)",
                recipe_id,
                params.user_id,
                index,
                ingredient.amount,
                category_ref
            )
            .execute(params.db.as_mut())
            .await
            .map_err(
                InSigError::map_db_err("Failed to insert a new recipe record", None)
            )?;
    }

    // Step 4: Create all the RecipeSections
    let sections_arr = &new_recipe_data.sections;
    for (section_index, section) in sections_arr.iter().enumerate() {
        // Convert index from a usize to an i32
        let section_index = i32::try_from(section_index).map_err(|err: std::num::TryFromIntError| {
            InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the sections in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
        })?;

        // Insert the new section record
        let recipe_section = sqlx::query_as!(
            RecipeSection,
            "INSERT INTO insigfig.\"RecipeSection\" (recipe_id, index, title)
                VALUES ($1, $2, $3) 
                RETURNING *;",
            recipe_id,
            section_index,
            section.title
        )
        .fetch_one(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            format!(
                "Failed to insert a new recipe section record at section index: {}",
                section_index
            ),
            None,
        ))?;

        // For each step in the section, create a new step record:
        for (step_index, step) in section.steps.iter().enumerate() {
            // Convert index from a usize to an i32
            let step_index = i32::try_from(step_index).map_err(|err: std::num::TryFromIntError| {
                InSigError::build("Could not convert a usize type to an i32 type... This happened while trying to enumerate all the steps in a recipe section. Perhaps this recipe is too complicated...")
                    .error_obj(err.into())
            })?;

            let _recipe_step = sqlx::query!(
                    "INSERT INTO insigfig.\"RecipeStep\" (recipe_id, recipe_section_id, index, instruction)
                    VALUES ($1, $2, $3, $4)",
                    recipe_id, recipe_section.id, step_index, step.instruction
                ).execute(params.db.as_mut())
                .await
                .map_err(
                    InSigError::map_db_err(format!(
                        "Failed to insert a new recipe step record at section index: {} and step index: {}",
                        section_index, step_index
                    ), None)
                )?;
        }
    }

    Ok(())
}

pub async fn get_updated_recipes(
    params: &mut UpdatedRecordRequestParams<'_>,
) -> Result<(), InSigError> {
    tracing::debug!("device last: {:?}", params.device_state);

    // First get all the recipe records that the device is missing (aka should be sent)
    // Filter by user_id to make sure we're only sending this users data back to them
    // Filter any records that had been last synced by this device
    // filter any records where the last_synced_at column is before the device's last synced at time stamp
    let recipes_to_send = sqlx::query!(
        "SELECT \
            \"RecipeRecord\".id as recipe_id, \
            \"RecipeRecord\".sync_token_id, \
            \"RecipeRecord\".title, \
            \"RecipeRecord\".category_ref, \
            \"RecipeRecord\".thumbnail_ref, \
            \"SyncToken\".*
        FROM insigfig.\"RecipeRecord\"
        INNER JOIN 
            -- Inner join to get the sync token
            insigfig.\"SyncToken\" ON insigfig.\"RecipeRecord\".sync_token_id = insigfig.\"SyncToken\".id 
        WHERE
            -- Check we only send to the correct user and anything that happened after the last_synced_at time
            insigfig.\"SyncToken\".user_id = $1
            AND insigfig.\"SyncToken\".last_synced_at >= $2

            -- Sometimes, the device will request to download records that itself is marked as the synced_by_device_id
            -- This clause essentially means: if fetch_all_records_since_last_synced_at, then always send the record, 
            --  otherwise, only send the record if it was synced by a different device
            AND (
                (insigfig.\"SyncToken\".synced_by_device_id <> $3 AND $4 = false)
                OR ($4 = true)
            )
        ;",
        params.user_id,
        params.device_state.last_synced_at, // TODO: What if this is null?
        params.device_state.id, 
        params.fetch_all_records_since_last_synced_at,
    ).fetch_all(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err("Failed to query while attempting to find all recipe records that should be sent to the client", None))?;

    // Separate out recipes and tokens so that we can load related records using the .load_many() functions
    for recipe_data in recipes_to_send.into_iter() {
        let recipe_sync_token = SyncToken {
            id: recipe_data.id,
            user_id: recipe_data.user_id,
            token_id: recipe_data.token_id,
            synced_by_device_id: recipe_data.synced_by_device_id,
            sync_status: recipe_data.sync_status,
            last_synced_at: recipe_data.last_synced_at,
            last_updated_at: recipe_data.last_updated_at,
            created_at: recipe_data.created_at,
            soft_deleted_at: recipe_data.soft_deleted_at,
            hard_deleted_at: recipe_data.hard_deleted_at,
        };

        let ingredients = load_recipe_ingredients(params, recipe_data.recipe_id).await?;

        let recipe_delta = RecipeDelta {
            title: recipe_data.title,
            thumbnail: convert_asset_id_to_token_ref(params, recipe_data.thumbnail_ref).await?,
            assets: load_recipe_assets(params, recipe_data.recipe_id).await?,
            category: convert_category_id_to_token_ref(params, recipe_data.category_ref).await?,
            ingredients: convert_ingredients_to_client(params, &ingredients).await?,
            sections: load_recipe_sections(params, recipe_data.recipe_id).await?,
            sync_token: ClientSyncToken::from_model(&recipe_sync_token, None),
        };
        params.response_cache.add_recipe(recipe_delta);
    }

    Ok(())
}

async fn load_recipe_ingredients(
    params: &mut UpdatedRecordRequestParams<'_>,
    recipe_id: i32,
) -> Result<Vec<RecipeIngredient>, InSigError> {
    sqlx::query_as!(
        RecipeIngredient,
        "SELECT * 
        FROM insigfig.\"RecipeIngredient\"
        WHERE recipe_id = $1",
        recipe_id
    )
    .fetch_all(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to fetch recipe ingredients associated with recipes",
        None,
    ))
}

async fn load_recipe_assets(
    params: &mut UpdatedRecordRequestParams<'_>,
    recipe_id: i32,
) -> Result<Vec<client_types::SyncTokenRef>, InSigError> {
    let found_assets = sqlx::query!(
        "SELECT *
        FROM insigfig.\"RecipeAssetLink\"
        WHERE recipe_id = $1",
        recipe_id
    )
    .fetch_all(params.db.as_mut())
    .await
    .map_err(InSigError::map_db_err(
        "Failed to fetch recipe ingredients associated with recipes",
        None,
    ))?;

    let mut asset_sync_tokens: Vec<client_types::SyncTokenRef> = Vec::new();

    for asset in found_assets {
        if let Some(asset_token) =
            convert_asset_id_to_token_ref(params, Some(asset.asset_id)).await?
        {
            asset_sync_tokens.push(asset_token);
        }
    }

    return Ok(asset_sync_tokens);
}

async fn load_recipe_sections(
    params: &mut UpdatedRecordRequestParams<'_>,
    recipe_id: i32,
) -> Result<Vec<client_types::Section>, InSigError> {
    let recipe_sections = sqlx::query!(
        "SELECT insigfig.\"RecipeSection\".index as recipe_section_index, 
                insigfig.\"RecipeSection\".title as recipe_section_title,
                insigfig.\"RecipeStep\".index as recipe_step_index,
                insigfig.\"RecipeStep\".instruction as recipe_step_instruction
        FROM insigfig.\"RecipeSection\"
        INNER JOIN insigfig.\"RecipeStep\" ON insigfig.\"RecipeSection\".id = insigfig.\"RecipeStep\".recipe_section_id
        WHERE insigfig.\"RecipeSection\".recipe_id = $1
            AND insigfig.\"RecipeStep\".recipe_id = $1
        ORDER BY recipe_section_index ASC, recipe_step_index ASC", 
    recipe_id)
        .fetch_all(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch recipe ingredients associated with recipes",
            None,
        ))?;

    let mut mapped_recipe_sections: Vec<client_types::Section> = Vec::new();
    for section in recipe_sections.iter() {
        let section_index = usize::try_from(section.recipe_section_index).map_err(|err: std::num::TryFromIntError| {
            InSigError::build("Could not convert an i32 to a usize type... This happened while trying to enumerate all the sections in a recipe. Perhaps this recipe is too complicated...")
                .error_obj(err.into())
        })?;

        if let Some(partial_section) = mapped_recipe_sections.get_mut(section_index) {
            partial_section.steps.push(client_types::Step {
                instruction: section.recipe_step_instruction.to_owned(),
            })
        } else {
            mapped_recipe_sections.push(client_types::Section {
                title: section.recipe_section_title.to_owned(),
                steps: vec![client_types::Step {
                    instruction: section.recipe_step_instruction.to_owned(),
                }],
            })
        }
    }

    Ok(mapped_recipe_sections)
}

/// Given a category record ID, this function will fetch it's sync token and return a client_types::SyncTokenRef
async fn convert_category_id_to_token_ref(
    params: &mut UpdatedRecordRequestParams<'_>,
    category_id: Option<i32>,
) -> Result<Option<client_types::SyncTokenRef>, InSigError> {
    let category = sqlx::query!(
        "SELECT insigfig.\"SyncToken\".*, insigfig.\"CategoryRecord\".name, insigfig.\"CategoryRecord\".descriptor 
        FROM insigfig.\"SyncToken\"
        INNER JOIN insigfig.\"CategoryRecord\" ON insigfig.\"SyncToken\".id = insigfig.\"CategoryRecord\".sync_token_id
        WHERE insigfig.\"CategoryRecord\".id = $1;",
        category_id
    ).fetch_optional(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Could not get the sync token associated with a category",
            None,
        ))?;

    if let Some(category) = category {
        let saved_token_id = category.token_id;
        // Add the category record to the list of things to send to the client
        let client_category_record = CategoryDelta {
            name: category.name,
            descriptor: category.descriptor,
            sync_token: ClientSyncToken::from_model(
                &SyncToken {
                    id: category.id,
                    user_id: category.user_id,
                    token_id: category.token_id,
                    synced_by_device_id: category.synced_by_device_id,
                    sync_status: category.sync_status,
                    last_synced_at: category.last_synced_at,
                    last_updated_at: category.last_updated_at,
                    created_at: category.created_at,
                    soft_deleted_at: category.soft_deleted_at,
                    hard_deleted_at: category.hard_deleted_at,
                },
                None,
            ),
        };

        params.response_cache.add_category(client_category_record);

        return Ok(Some(client_types::SyncTokenRef {
            token_id: Some(saved_token_id),
            transient_id: None,
        }));
    }
    Ok(None)
}

/// Given an asset record ID, this function will fetch it's sync token and return a client_types::SyncTokenRef
/// it will also add the asset to the list of records to send back to the client
async fn convert_asset_id_to_token_ref(
    params: &mut UpdatedRecordRequestParams<'_>,
    asset_id: Option<i32>,
) -> Result<Option<client_types::SyncTokenRef>, InSigError> {
    let asset = sqlx::query!(
        "SELECT \
            insigfig.\"SyncToken\".*, \
            insigfig.\"DeviceSyncState\".server_device_id as src_server_device_id, \
            insigfig.\"AssetRecord\".asset_descriptor, \
            insigfig.\"AssetRecord\".src_device_id, \
            insigfig.\"AssetRecord\".caption, \
            insigfig.\"AssetRecord\".client_file_name, \
            insigfig.\"AssetRecord\".client_identifier,\
            insigfig.\"AssetRecord\".video_duration,\
            insigfig.\"AssetRecord\".asset_creation_date,\
            insigfig.\"AssetRecord\".asset_modification_date,\
            insigfig.\"AssetRecord\".asset_type
        FROM insigfig.\"SyncToken\"
        INNER JOIN \
            insigfig.\"AssetRecord\" ON insigfig.\"SyncToken\".id = insigfig.\"AssetRecord\".sync_token_id
        INNER JOIN \
            insigfig.\"DeviceSyncState\" ON insigfig.\"DeviceSyncState\".id = insigfig.\"AssetRecord\".src_device_id
        WHERE insigfig.\"AssetRecord\".id = $1;",
        asset_id
    ).fetch_optional(params.db.as_mut())
        .await
        .map_err(InSigError::map_db_err(
            "Could not get the sync token associated with a category",
            None,
        ))?;

    if let Some(asset) = asset {
        let saved_token_id = asset.token_id;
        // Add the category record to the list of things to send to the client
        let client_asset_record = AssetDelta {
            caption: asset.caption,
            file_name: asset.client_file_name,
            video_duration: asset.video_duration,
            asset_creation_date: asset.asset_creation_date, 
            asset_modification_date: asset.asset_modification_date,
            original_identifier: asset.client_identifier,
            asset_type: asset.asset_type,
            asset_descriptor: AssetDescriptor::from_client(&asset.asset_descriptor),
            sync_token: ClientSyncToken::from_model(
                &SyncToken {
                    id: asset.id,
                    user_id: asset.user_id,
                    token_id: asset.token_id,
                    synced_by_device_id: asset.synced_by_device_id,
                    sync_status: asset.sync_status,
                    last_synced_at: asset.last_synced_at,
                    last_updated_at: asset.last_updated_at,
                    created_at: asset.created_at,
                    soft_deleted_at: asset.soft_deleted_at,
                    hard_deleted_at: asset.hard_deleted_at,
                },
                None,
            ),
            src_server_device_id: asset.src_server_device_id,
        };

        params.response_cache.add_asset(client_asset_record);

        return Ok(Some(client_types::SyncTokenRef {
            token_id: Some(saved_token_id),
            transient_id: None,
        }));
    }
    Ok(None)
}

/// Given an array of ingredients (fetched from the database), converts them to an array of client_types::Ingredient structs
async fn convert_ingredients_to_client(
    params: &mut UpdatedRecordRequestParams<'_>,
    ingredients: &[RecipeIngredient],
) -> Result<Vec<client_types::Ingredient>, InSigError> {
    let mut mapped_categories = Vec::new();
    for ingredient in ingredients.iter() {
        mapped_categories
            .push(convert_category_id_to_token_ref(params, ingredient.category_ref).await?);
    }

    let mut converted_ingredients: Vec<client_types::Ingredient> = Vec::new();
    for (ingredient_model, category_ref) in ingredients.iter().zip(mapped_categories) {
        if let Some(category_ref) = category_ref {
            // if let Some(category_mode) = category_model {
            converted_ingredients.push(client_types::Ingredient {
                amount: ingredient_model
                    .amount
                    .as_ref()
                    .map_or(String::new(), |s| s.to_owned()),
                category: category_ref,
            })
        }
    }

    Ok(converted_ingredients)
}
