use chrono::{DateTime, FixedOffset};
use sea_orm::{
    ActiveModelTrait, ActiveValue, ColumnTrait, DatabaseConnection, EntityTrait, LoaderTrait,
    QueryFilter,
};
use uuid::Uuid;

use crate::{
    schema::{self},
    utils::insigerror::InSigError,
};

use super::client_types;

pub async fn get_device_state(
    db: &DatabaseConnection,
    user_id: &String,
    state: &client_types::ClientDeviceSyncState,
) -> Result<schema::device_sync_state::Model, InSigError> {
    let mut fetched_state: Option<schema::device_sync_state::Model> = None;

    // Try to fetch using a server device ID and a client device ID
    if let Some(server_device_id) = state.server_device_id {
        fetched_state = schema::device_sync_state::Entity::find()
            .filter(schema::device_sync_state::Column::ClientDeviceId.eq(state.client_device_id))
            .filter(schema::device_sync_state::Column::ServerDeviceId.eq(server_device_id))
            .filter(schema::device_sync_state::Column::UserId.eq(user_id))
            .one(db)
            .await
            .map_err(InSigError::map_db_err("Failed to fetch device state"))?;
    }

    // If no record found, or if there was no server device ID specified, try to query without a server device ID
    if fetched_state.is_none() {
        fetched_state = schema::device_sync_state::Entity::find()
            .filter(schema::device_sync_state::Column::ClientDeviceId.eq(state.client_device_id))
            .filter(schema::device_sync_state::Column::UserId.eq(user_id))
            .one(db)
            .await
            .map_err(InSigError::map_db_err("Failed to fetch device state"))?;
    }

    // If we found a matching record, update it and return it
    if let Some(fetched_state) = fetched_state {
        return Ok(fetched_state);
    }

    // Otherwise, create a new device state record
    let new_state = schema::device_sync_state::ActiveModel {
        id: ActiveValue::NotSet,
        user_id: ActiveValue::Set(user_id.to_owned()),
        server_device_id: ActiveValue::Set(Uuid::new_v4()),
        client_device_id: ActiveValue::Set(state.client_device_id),
        last_synced_at: ActiveValue::NotSet, // TODO: figure out updating the time stamp
        created_at: ActiveValue::Set(chrono::Utc::now().into()),
    };

    let inserted_state = new_state
        .insert(db)
        .await
        .map_err(InSigError::map_db_err("Failed to insert new device state"))?;

    Ok(inserted_state)
}

pub async fn update_device_state(
    db: &DatabaseConnection,
    prev_state: schema::device_sync_state::Model,
    using_last_synced_at: Option<DateTime<FixedOffset>>,
) -> Result<schema::device_sync_state::Model, InSigError> {
    let mut updated_state: schema::device_sync_state::ActiveModel = prev_state.into();

    if using_last_synced_at.is_some() {
        updated_state.last_synced_at = ActiveValue::Set(using_last_synced_at);
    } else {
        updated_state.last_synced_at = ActiveValue::Set(Some(chrono::Utc::now().into()));
    }

    let updated_state = updated_state
        .update(db)
        .await
        .map_err(InSigError::map_db_err("Failed to update device state"))?;
    Ok(updated_state)
}

























pub async fn get_updated_recipes(
    db: &DatabaseConnection,
    _state: &schema::device_sync_state::Model,
    _user_id: &str,
) -> Result<Vec<client_types::RecipeDelta>, Box<InSigError>> {
    // let query = schema::recipe_record::Entity::find()
    //     .find_also_related(schema::sync_token::Entity)
    //     // Filter by user_id to make sure we're only sending this users data back to them
    //     .filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
    //     // Filter any records that had been last synced by this device
    //     .filter(
    //         Condition::all()
    //             .not()
    //             .add(schema::sync_token::Column::SyncedByDeviceId.eq(state.id)),
    //     )
    //     // filter any records where the last_synced_at column is before the device's last synced at time stamp (note: condition is inverted)
    //     .filter(schema::sync_token::Column::LastSyncedAt.lte(state.last_synced_at))
    //     .build(DbBackend::Postgres)
    //     .to_string();
    // println!("The constructed query: {}", query);

    // First get all the recipe records that the device is missing (aka should be sent)
    let recipes_and_sync_tokens = schema::recipe_record::Entity::find()
        // .find_also_related(schema::sync_token::Entity)
        // Filter by user_id to make sure we're only sending this users data back to them
        // .filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
        // // Filter any records that had been last synced by this device
        // .filter(Condition::all().not().add(schema::sync_token::Column::SyncedByDeviceId.eq(state.id)))
        // // filter any records where the last_synced_at column is before the device's last synced at time stamp (note: condition is inverted)
        // .filter(schema::sync_token::Column::LastSyncedAt.lte(state.last_synced_at))
        .all(db)
        .await
        .map_err(InSigError::map_db_err("Failed to query while attempting to find all recipe records that should be sent to the client"))?;
    dbg!(&recipes_and_sync_tokens);

    let recipes_and_sync_tokens = schema::recipe_record::Entity::find()
        .find_also_related(schema::sync_token::Entity)
        // Filter by user_id to make sure we're only sending this users data back to them
        // .filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
        // // Filter any records that had been last synced by this device
        // .filter(Condition::all().not().add(schema::sync_token::Column::SyncedByDeviceId.eq(state.id)))
        // // filter any records where the last_synced_at column is before the device's last synced at time stamp (note: condition is inverted)
        // .filter(schema::sync_token::Column::LastSyncedAt.lte(state.last_synced_at))
        .all(db)
        .await
        .map_err(InSigError::map_db_err("Failed to query while attempting to find all recipe records that should be sent to the client"))?;
    dbg!(&recipes_and_sync_tokens);

    let mut recipes: Vec<schema::recipe_record::Model> = Vec::new();
    let mut tokens: Vec<Option<schema::sync_token::Model>> = Vec::new();

    for (recipe, token) in recipes_and_sync_tokens.into_iter() {
        recipes.push(recipe);
        tokens.push(token);
    }

    // let (recipes, tokens) = recipes_and_sync_tokens
    //     .into_iter()
    //     .fold(
    //         (Vec::new(), Vec::new()),
    //         |(recipe_acc, token_acc), (recipe, token)| {
    //             recipe_acc.push(recipe);
    //             token_acc.push(token);
    //             return (recipe_acc, token_acc);
    //         },
    //     );
    //     //.collect();

    let sync_tokens = recipes
        .load_one(schema::sync_token::Entity, db)
        .await
        .map_err(InSigError::map_db_err(
            "Failed to fetch sync tokens associated with recipes",
        ))?;

    let category_record = recipes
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
    let mut loaded_steps: Vec<(
        Vec<schema::recipe_section::Model>,
        Vec<Vec<schema::recipe_step::Model>>,
    )> = Vec::new();
    for section_model in recipe_sections {
        let steps_in_section = section_model
            .load_many(schema::recipe_step::Entity, db)
            .await
            .map_err(InSigError::map_db_err(
                "Failed to fetch recipe sections associated with recipes",
            ))?;
        loaded_steps.push((section_model, steps_in_section));
    }

    dbg!(recipes);
    dbg!(sync_tokens);
    dbg!(category_record);
    dbg!(ingredients);
    dbg!(loaded_steps);

    // // First get all the recipe records that the device is missing (aka should be sent)
    // let recipes_and_sync_tokens_to_send = schema::recipe_record::Entity::find()
    //     .find_also_related(schema::sync_token::Entity)
    //     // Filter by user_id to make sure we're only sending this users data back to them
    //     .filter(schema::sync_token::Column::UserId.eq(user_id.to_owned()))
    //     // Filter any records that had been last synced by this device
    //     .filter(Condition::all().not().add(schema::sync_token::Column::SyncedByDeviceId.eq(state.client_device_id)))
    //     // filter any records where the last_synced_at column is before the device's last synced at time stamp (note: condition is inverted)
    //     .filter(schema::sync_token::Column::LastSyncedAt.lte(state.last_synced_at))
    //     .all(db)
    //     .await
    //     .map_err(InSigError::map_db_err("Failed to query while attempting to find all recipe_ids that should be sent to the client"))?;

    // let mut recipe_map: HashMap<i32, client_types::RecipeDelta> = HashMap::new();

    // let recipe_ids: Vec<i32> = recipes_and_sync_tokens_to_send
    //     .iter()
    //     .map(|(recipe_model, token)| {
    //         if let Some(token) = token {
    //             recipe_model.load_many(schema::category_record::Entity, db);
    //             recipe_map.insert(
    //                 recipe_model.id,
    //                 client_types::RecipeDelta {
    //                     title: recipe_model.title.to_owned(),
    //                     category: None,
    //                     ingredients: None,
    //                     sections: None,
    //                     sync_token: client_types::ClientSyncToken::from_model(token, None),
    //                 },
    //             );
    //         }
    //         return recipe_model.id;
    //     })
    //     .collect();

    // // Fetch all the categories
    // // let categories = schema::recipe_ingredient::Entity::find()
    // //     .filter(schema::recipe_ingredient::Column::RecipeId.is_in(v));

    // let temp = schema::recipe_record::Entity::find()
    //     .find_with_related(schema::category_record::Entity)
    //     .all(db)
    //     .await;

    // dbg!(temp);
    Ok(Vec::new())
}
