use sea_orm::{ActiveModelTrait, ActiveValue, ColumnTrait, EntityTrait, ModelTrait, QueryFilter};

use crate::{
    schema::{self},
    utils::insigerror::InSigError,
};

use super::{category_actions, client_types, sync_actions::CommonParams, sync_token_actions};

pub async fn process_recipe_delta(
    params: &CommonParams<'_>,
    recipe_delta: &client_types::RecipeDelta,
) -> Result<schema::sync_token::Model, InSigError> {
    // Based on whether there was a new token created,
    // we'll either insert a new record, up find and update the existing one
    let (is_new_recipe, sync_token) =
        sync_token_actions::update_server_sync_token(params, &recipe_delta.sync_token).await?;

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
            Some(category_transient_ref) => ActiveValue::Set(
                category_actions::get_category_ref(params, category_transient_ref).await?,
            ),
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
            let category_ref =
                category_actions::get_category_ref(params, &ingredient.category).await?;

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
