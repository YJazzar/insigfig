mod common;
use crate::common::TestApp;
use chrono::{DateTime, FixedOffset, TimeZone};
use insigfig::{
    routers::sync_hub::{
        client_types::{
            self, CategoryDelta, ClientSyncToken, Ingredient, RecipeDelta, SyncPacket, SyncTokenRef,
        },
        response_types,
    },
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

/// Adds a new recipe record
#[tokio::test]
async fn add_new_recipe() {
    // Setup
    let app = TestApp::spawn_app().await;

    // Insert the category record
    let body = create_new_recipe_sync_packet();
    let response = app
        .send_post("/sync_hub/upload/sync_packet", &body, true)
        .await;

    // Assert a successful request
    assert!(response.status().is_success());
    assert_ne!(Some(0), response.content_length());

    let response = response
        .json::<InSigSuccess<response_types::SyncPacketReply>>()
        .await
        .expect("Could not convert the response body to JSON (probably a type error)");
    tracing::info!("{:#?}", response);
    let response = response.payload;

    // Query the database for the category
    let all_category_records = sqlx::query!("SELECT * FROM insigfig.\"CategoryRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new category");
    let all_sync_records = sqlx::query!("SELECT * FROM insigfig.\"SyncToken\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new sync token");
    let all_device_records = sqlx::query!("SELECT * FROM insigfig.\"DeviceSyncState\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_records = sqlx::query!("SELECT * FROM insigfig.\"RecipeRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_ingredients = sqlx::query!("SELECT * FROM insigfig.\"RecipeIngredient\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_sections = sqlx::query!("SELECT * FROM insigfig.\"RecipeSection\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_steps = sqlx::query!("SELECT * FROM insigfig.\"RecipeStep\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");

    // Assert lengths
    assert_eq!(
        all_category_records.len(),
        3,
        "Expected to have three inserted category record"
    );
    assert_eq!(
        all_sync_records.len(),
        4,
        "Expected to have exactly four sync record"
    );
    assert_eq!(
        all_device_records.len(),
        1,
        "Expected to have exactly one device record"
    );
    assert_eq!(
        all_recipe_records.len(),
        1,
        "Expected to have exactly one recipe record"
    );
    assert_eq!(
        all_recipe_ingredients.len(),
        2,
        "Expected to have exactly one two recipe ingredients"
    );
    assert_eq!(
        all_recipe_sections.len(),
        1,
        "Expected to have exactly one recipe section"
    );
    assert_eq!(
        all_recipe_steps.len(),
        3,
        "Expected to have exactly one recipe section"
    );

    let recipe_record = all_recipe_records
        .get(0)
        .expect("Expected to have at least one recipe record");
    let recipe_sync_record = all_sync_records
        .get(3)
        .expect("Expected to have at least one sync token");
    let device_sync_state = all_device_records
        .get(0)
        .expect("Expected to have at least one device sync state");

    // Assert that the correct data values got saved
    assert_eq!(recipe_record.title, body.recipe_deltas[0].title,);
    assert_eq!(
        recipe_record.category_ref.unwrap(),
        all_category_records[0].id,
    );
    assert_eq!(recipe_record.sync_token_id, recipe_sync_record.id,);
    assert_eq!(
        recipe_record.user_id, recipe_sync_record.user_id,
        "Checking the user IDs match (between recipe record and sync token)"
    );
    assert_eq!(
        recipe_sync_record.user_id, device_sync_state.user_id,
        "Checking the user IDs match (between sync token and device sync state)"
    );
    assert_eq!(
        device_sync_state.client_device_id, body.device_sync_state.client_device_id,
        "Checking that the correct client ID was saved"
    );

    // Assert that the HTTP response matches data from the database
    assert_eq!(
        response.device_sync_state.client_device_id, device_sync_state.client_device_id,
        "Checking the server and the client agree on the client device id"
    );
    assert_eq!(
        response.device_sync_state.server_device_id.is_some(),
        true,
        "Checking that the server replied something as the server device id"
    );
    assert_eq!(
        response.device_sync_state.server_device_id.unwrap(),
        device_sync_state.server_device_id,
        "Checking that the server replied back with the correct server device id"
    );
    assert_eq!(
        response.device_sync_state.last_synced_at.is_some(),
        true,
        "Checking that the server has set something in the device's last_synced_at column"
    );
    assert_eq!(
        response.device_sync_state.last_synced_at.unwrap(),
        Into::<DateTime<FixedOffset>>::into(chrono::Utc.timestamp_nanos(0)),
        "Checking that the server has set the correct value (something really old) in the device's last_synced_at column"
    );
    assert_eq!(
        response.sync_tokens.len(),
        4,
        "Checking that only one sync token was sent back"
    );
    assert_eq!(
        response.sync_tokens[0].id.token_id.is_some(),
        true,
        "Checking that the server returned something as the token_id"
    );
    assert_eq!(
        response.sync_tokens[3].id.token_id.unwrap(),
        recipe_sync_record.token_id,
        "Checking that the correct token_id was sent back by the server"
    );
    assert_eq!(
        response.sync_tokens[3].id.transient_id, body.recipe_deltas[0].sync_token.id.transient_id,
        "Checking that the correct transient id was sent back by the server"
    );
    assert_eq!(
        response.sync_tokens[3].last_updated_at.is_some(),
        true,
        "Checking that a last_updated_at is now populated"
    );
    assert_eq!(
        response.sync_tokens[3].last_synced_at.is_some(),
        true,
        "Checking that a last_synced_at is now populated"
    );

    // Teardown
    app.tear_down().await;
}

/// Adds a new recipe record
#[tokio::test]
async fn edit_existing_category() {
    // Setup
    let app = TestApp::spawn_app().await;

    let original_body = create_new_recipe_sync_packet();
    let original_response = app
        .send_post("/sync_hub/upload/sync_packet", &original_body, true)
        .await;

    // Assert a successful request
    assert!(original_response.status().is_success());
    assert_ne!(Some(0), original_response.content_length());
    let original_response: InSigSuccess<response_types::SyncPacketReply> =
        app.get_response_json(original_response).await;

    // Edit the category's name and stuff
    let mut edited_body = original_body.clone();
    edited_body.device_sync_state = original_response.payload.device_sync_state.clone();
    edited_body.category_deltas = vec![];
    edited_body.recipe_deltas[0].sync_token = original_response.payload.sync_tokens[3].clone();
    edited_body.recipe_deltas[0].category = None;
    edited_body.recipe_deltas[0].ingredients = vec![];
    edited_body.recipe_deltas[0].sections = vec![];
    edited_body.recipe_deltas[0].title = Some("Edited title".to_owned());

    let response = app
        .send_post("/sync_hub/upload/sync_packet", &edited_body, true)
        .await;

    // Assert a successful request
    assert!(response.status().is_success());
    assert_ne!(Some(0), response.content_length());

    let response: InSigSuccess<response_types::SyncPacketReply> =
        app.get_response_json(response).await;
    tracing::info!("{:#?}", response);
    let edited_response = response.payload;

    // Query the database for the category
    let all_category_records = sqlx::query!("SELECT * FROM insigfig.\"CategoryRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new category");
    let all_sync_records = sqlx::query!("SELECT * FROM insigfig.\"SyncToken\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new sync token");
    let all_device_records = sqlx::query!("SELECT * FROM insigfig.\"DeviceSyncState\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_records = sqlx::query!("SELECT * FROM insigfig.\"RecipeRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_ingredients = sqlx::query!("SELECT * FROM insigfig.\"RecipeIngredient\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_sections = sqlx::query!("SELECT * FROM insigfig.\"RecipeSection\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_steps = sqlx::query!("SELECT * FROM insigfig.\"RecipeStep\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");

    // Assert lengths
    assert_eq!(
        all_category_records.len(),
        3,
        "Expected to have three inserted category record"
    );
    assert_eq!(
        all_sync_records.len(),
        4,
        "Expected to have exactly four sync record"
    );
    assert_eq!(
        all_device_records.len(),
        1,
        "Expected to have exactly one device record"
    );
    assert_eq!(
        all_recipe_records.len(),
        1,
        "Expected to have exactly one recipe record"
    );
    assert_eq!(
        all_recipe_ingredients.len(),
        0,
        "Expected to have exactly one two recipe ingredients"
    );
    assert_eq!(
        all_recipe_sections.len(),
        0,
        "Expected to have exactly one recipe section"
    );
    assert_eq!(
        all_recipe_steps.len(),
        0,
        "Expected to have exactly one recipe section"
    );

    let recipe_record = all_recipe_records
        .get(0)
        .expect("Expected to have at least one recipe record");
    let recipe_sync_record = all_sync_records
        .get(3)
        .expect("Expected to have at least one sync token");
    let device_sync_state = all_device_records
        .get(0)
        .expect("Expected to have at least one device sync state");

    // Assert that the correct data values got saved
    assert_eq!(recipe_record.title, edited_body.recipe_deltas[0].title);
    assert_eq!(recipe_record.category_ref.is_none(), true);
    assert_eq!(recipe_record.sync_token_id, recipe_sync_record.id);
    assert_eq!(recipe_record.user_id, recipe_sync_record.user_id,);
    assert_eq!(recipe_sync_record.user_id, device_sync_state.user_id,);

    // Assert that the HTTP response matches data from the database
    assert_eq!(
        edited_body.device_sync_state.client_device_id,
        device_sync_state.client_device_id
    );
    assert_eq!(
        edited_body.device_sync_state.server_device_id,
        original_response.payload.device_sync_state.server_device_id,
    );
    assert_eq!(
        edited_body.device_sync_state.server_device_id.unwrap(),
        device_sync_state.server_device_id,
        "Checking that the server replied back with the correct server device id"
    );
    assert_eq!(
        edited_body.device_sync_state.last_synced_at.is_some(),
        true,
        "Checking that the server has set something in the device's last_synced_at column"
    );
    assert_eq!(
        edited_body.device_sync_state.last_synced_at.unwrap(),
        Into::<DateTime<FixedOffset>>::into(chrono::Utc.timestamp_nanos(0)),
        "Checking that the server has set the correct value (something really old) in the device's last_synced_at column"
    );
    assert_eq!(
        edited_response.sync_tokens.len(),
        1,
        "Checking that only one sync token was sent back"
    );
    assert_eq!(
        edited_response.sync_tokens[0].id.token_id.unwrap(),
        recipe_sync_record.token_id,
        "Checking that the correct token_id was sent back by the server"
    );
    assert_eq!(
        edited_response.sync_tokens[0].id.transient_id,
        edited_body.recipe_deltas[0].sync_token.id.transient_id,
        "Checking that the correct transient id was sent back by the server"
    );
    assert_eq!(
        edited_response.sync_tokens[0].last_updated_at.is_some(),
        true,
        "Checking that a last_updated_at is now populated"
    );
    assert_eq!(
        edited_response.sync_tokens[0].last_synced_at.is_some(),
        true,
        "Checking that a last_synced_at is now populated"
    );

    // Teardown
    app.tear_down().await;
}

/// Tests that if a recipe is sent incorrectly (ex: missing category ref), then nothing is saved to the database
#[tokio::test]
async fn no_recipe_changes_when_transaction_fails() {
    // Setup
    let app = TestApp::spawn_app().await;

    let mut original_body = create_new_recipe_sync_packet();
    original_body.recipe_deltas[0].category = Some(SyncTokenRef {
        token_id: None,
        transient_id: Some("fake transient ID that doesn't exist".to_string()),
    });
    let original_response = app
        .send_post("/sync_hub/upload/sync_packet", &original_body, true)
        .await;

    // Assert a failed request
    assert!(!original_response.status().is_success());
    assert_ne!(Some(0), original_response.content_length());
    let original_response: InSigError = app.get_response_json(original_response).await;

    // Query the database for the category
    let all_category_records = sqlx::query!("SELECT * FROM insigfig.\"CategoryRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new category");
    let all_sync_records = sqlx::query!("SELECT * FROM insigfig.\"SyncToken\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new sync token");
    let all_device_records = sqlx::query!("SELECT * FROM insigfig.\"DeviceSyncState\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_records = sqlx::query!("SELECT * FROM insigfig.\"RecipeRecord\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_ingredients = sqlx::query!("SELECT * FROM insigfig.\"RecipeIngredient\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_sections = sqlx::query!("SELECT * FROM insigfig.\"RecipeSection\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");
    let all_recipe_steps = sqlx::query!("SELECT * FROM insigfig.\"RecipeStep\";")
        .fetch_all(&app.db)
        .await
        .expect("Failed to query the database for the new device sync state");

    // Assert lengths
    assert_eq!(
        all_category_records.len(),
        0,
        "Expected to have three inserted category record"
    );
    assert_eq!(
        all_sync_records.len(),
        0,
        "Expected to have exactly four sync record"
    );
    assert_eq!(
        all_device_records.len(),
        0,
        "Expected to have exactly one device record"
    );
    assert_eq!(
        all_recipe_records.len(),
        0,
        "Expected to have exactly one recipe record"
    );
    assert_eq!(
        all_recipe_ingredients.len(),
        0,
        "Expected to have exactly one two recipe ingredients"
    );
    assert_eq!(
        all_recipe_sections.len(),
        0,
        "Expected to have exactly one recipe section"
    );
    assert_eq!(
        all_recipe_steps.len(),
        0,
        "Expected to have exactly one recipe section"
    );

    // Teardown
    app.tear_down().await;
}

fn generate_category_delta(name: &str, descriptor: &str) -> CategoryDelta {
    CategoryDelta {
        name: name.to_owned(),
        descriptor: descriptor.to_owned(),
        sync_token: ClientSyncToken {
            id: SyncTokenRef {
                token_id: None,
                transient_id: Some(format!("{} transient ID", name)),
            },
            sync_status: "hasChanges".to_owned(),
            soft_deleted_at: None,
            hard_deleted_at: None,
            last_updated_at: None,
            created_at: chrono::Utc::now(),
            last_synced_at: Some(chrono::Utc::now()),
        },
    }
}

fn create_new_recipe_sync_packet() -> SyncPacket {
    let cat_deltas = vec![
        generate_category_delta("category 1", "descriptor 1"),
        generate_category_delta("category 2", "descriptor 2"),
        generate_category_delta("category 3", "descriptor 2"),
    ];

    insigfig::routers::sync_hub::client_types::SyncPacket {
        category_deltas: cat_deltas.clone(),
        recipe_deltas: vec![RecipeDelta {
            title: Some("Recipe 1 test".to_owned()),
            category: Some(cat_deltas[0].sync_token.id.clone()),
            ingredients: vec![
                Ingredient {
                    amount: "100".to_owned(),
                    category: cat_deltas[1].sync_token.id.clone(),
                },
                Ingredient {
                    amount: "2".to_owned(),
                    category: cat_deltas[2].sync_token.id.clone(),
                },
            ],
            sections: vec![client_types::Section {
                title: Some("section title".to_owned()),
                steps: vec![
                    client_types::Step {
                        instruction: Some("Hi there 1".to_owned()),
                    },
                    client_types::Step {
                        instruction: Some("Hi there 2 ".to_owned()),
                    },
                    client_types::Step {
                        instruction: Some("Hi there 3".to_owned()),
                    },
                ],
            }],
            sync_token: ClientSyncToken {
                id: SyncTokenRef {
                    token_id: None,
                    transient_id: Some("recipe transient ID".to_owned()),
                },
                sync_status: "hasChanges".to_owned(),
                soft_deleted_at: None,
                hard_deleted_at: None,
                last_updated_at: None,
                created_at: chrono::Utc::now(),
                last_synced_at: Some(chrono::Utc::now()),
            },
        }],
        device_sync_state: insigfig::routers::sync_hub::client_types::ClientDeviceSyncState {
            client_device_id: uuid::Uuid::new_v4(),
            server_device_id: None,
            last_synced_at: None,
        },
    }
}
