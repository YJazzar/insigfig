use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, Condition, DatabaseConnection, EntityTrait,
    LoaderTrait, ModelTrait, QueryFilter, QueryTrait,
};

use crate::{
    schema::{self},
    utils::insigerror::InSigError,
};

use super::{
    category_actions,
    client_types::{self},
    sync_actions::CommonParams,
    sync_token_actions,
};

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

pub async fn get_updated_recipes(
    db: &DatabaseConnection,
    state: &schema::device_sync_state::Model,
    _user_id: &str,
) -> Result<Vec<client_types::RecipeDelta>, Box<InSigError>> {
    // First get all the recipe records that the device is missing (aka should be sent)
    // Note to future self: We load the sync token in its entirety because we need to filter by SyncedByDeviceId and LastSyncedAt columns
    let recipes_and_sync_tokens = schema::recipe_record::Entity::find()
        .find_also_related(schema::sync_token::Entity)
        // Filter by user_id to make sure we're only sending this users data back to them
        //.filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
        // Filter any records that had been last synced by this device
        .filter(Condition::all().not().add(schema::sync_token::Column::SyncedByDeviceId.eq(state.id)))
        // filter any records where the last_synced_at column is before the device's last synced at time stamp (note: condition is inverted)
        .apply_if(state.last_synced_at, | query, v| {
            query.filter(schema::sync_token::Column::LastSyncedAt.lte(v))
        })
        .all(db)
        .await
        .map_err(InSigError::map_db_err("Failed to query while attempting to find all recipe records that should be sent to the client"))?;

    let mut recipes: Vec<schema::recipe_record::Model> = Vec::new();
    let mut tokens: Vec<Option<schema::sync_token::Model>> = Vec::new();

    // Separate out recipes and tokens so that we can load related records using the .load_many() functions
    for (recipe, token) in recipes_and_sync_tokens.into_iter() {
        recipes.push(recipe);
        tokens.push(token);
    }

    let categories = recipes
        .load_one(schema::category_record::Entity, db)
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch category records associated with recipes",
        ))?;

    let ingredients = recipes
        .load_many(schema::recipe_ingredient::Entity, db)
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch recipe ingredients associated with recipes",
        ))?;

    let recipe_sections = recipes
        .load_many(schema::recipe_section::Entity, db)
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch recipe sections associated with recipes",
        ))?;

    // For each section within every recipe, get the section steps
    // // loaded_steps array levels explained:
    // //  - Outer-most array -> coincides with the recipe
    // //  - Middle array -> coincides with the recipe section
    // //  - Inner-most array -> The actual steps (contained in the section indicated by the middle array)
    // let mut loaded_steps: Vec<Vec<Vec<schema::recipe_step::Model>>> = Vec::new();
    // for section_model in recipe_sections {
    //     let steps_in_section = section_model
    //         .load_many(schema::recipe_step::Entity, db)
    //         .await
    //         .map_err(InSigError::map_db_err(
    //             "Failed to fetch recipe sections associated with recipes",
    //         ))?;
    //     loaded_steps.push(steps_in_section);
    // }

    // Now that we have all the relevant recipe data loaded, let's pack everything together
    let mut recipe_deltas: Vec<client_types::RecipeDelta> = Vec::new();
    for (index, recipe_model) in recipes.iter().enumerate() {
        if let Some(Some(token)) = tokens.get(index) {
            let t = client_types::RecipeDelta {
                title: recipe_model.title.to_owned(),
                category: convert_category_model_to_token_ref(db, categories.get(index)).await?, // TODO: Must pass actual category to client
                ingredients: Some(
                    convert_ingredient_model_to_client(ingredients.get(index), db).await?,
                    // TODO: figure out how to pass the category records fetched within the converter to the client as well
                ), // ingredients.get(index),
                sections: convert_section_to_client(recipe_sections.get(index), db).await?,
                sync_token: client_types::ClientSyncToken::from_model(token, None),
            };
            recipe_deltas.push(t);
        }
        dbg!(convert_ingredient_model_to_client(ingredients.get(index), db).await?);
    }

    // dbg!(recipes);
    // dbg!(tokens);
    // dbg!(categories);
    // dbg!(ingredients);
    // dbg!(loaded_steps);

    Ok(recipe_deltas)
}

/// Given a category record, this function will fetch it's sync token and return a client_types::SyncTokenRef
async fn convert_category_model_to_token_ref(
    db: &DatabaseConnection,
    category: Option<&Option<schema::category_record::Model>>,
) -> Result<Option<client_types::SyncTokenRef>, InSigError> {
    if let Some(Some(category)) = category {
        if let Some(sync_token) = category
            .find_related(schema::sync_token::Entity)
            .one(db)
            .await
            .map_err(InSigError::map_db_err(
                "Could not get the sync token associated with a category",
            ))?
        {
            return Ok(Some(client_types::SyncTokenRef {
                token_id: Some(sync_token.token_id),
                transient_id: None,
            }));
        }
    }
    Ok(None)
}

/// Given an array of ingredients (fetched from the database), converts them to an array of client_types::Ingredient structs
async fn convert_ingredient_model_to_client(
    ingredients: Option<&Vec<schema::recipe_ingredient::Model>>,
    db: &DatabaseConnection,
) -> Result<Vec<client_types::Ingredient>, InSigError> {
    // Unwrap the ingredients array or return an empty array if nothing is found
    let ingredients = match ingredients {
        Some(ingredients) => ingredients,
        None => return Ok(Vec::new()),
    };

    let mapped_categories = ingredients
        .load_one(schema::category_record::Entity, db)
        .await
        .map_err(
            InSigError::map_db_err("Failed to fetch the category records that define recipe ingredients. This happened during a device's request to download new changes")
        )?;

    let mut converted_ingredients: Vec<client_types::Ingredient> = Vec::new();
    for (ingredient_model, category_model) in ingredients.iter().zip(mapped_categories) {
        if let Some(category_ref) =
            convert_category_model_to_token_ref(db, Some(&category_model)).await?
        {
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

async fn convert_section_to_client(
    sections: Option<&Vec<schema::recipe_section::Model>>,
    db: &DatabaseConnection,
) -> Result<Option<Vec<client_types::Section>>, InSigError> {
    let sections = match sections {
        Some(sections) => sections,
        None => return Ok(None),
    };

    let steps_matrix = sections
        .load_many(schema::recipe_step::Entity, db)
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch recipe sections associated with recipes",
        ))?;

    let mut converted_sections: Vec<client_types::Section> = Vec::new();
    for (current_section, mut steps_in_section) in sections.iter().zip(steps_matrix) {
        // Sort the steps
        steps_in_section.sort_by(|a, b| a.index.cmp(&b.index));

        dbg!(&steps_in_section);
        let constructed_section = client_types::Section {
            title: current_section.title.to_owned(),
            steps: steps_in_section
                .iter()
                .map(|step| client_types::Step {
                    instruction: step.instruction.to_owned(),
                })
                .collect(),
        };

        converted_sections.push(constructed_section);
    }

    Ok(Some(converted_sections))
}
