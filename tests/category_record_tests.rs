mod common;
use crate::common::TestApp;
use chrono::{DateTime, FixedOffset, TimeZone};
use insigfig::{
    routers::sync_hub::{
        client_types::{CategoryDelta, ClientSyncToken, SyncPacket, SyncTokenRef},
        response_types,
    },
    utils::insigsuccess::InSigSuccess,
};

/// Adds a new category record
#[tokio::test]
async fn add_new_category() {
    // Setup
    let app = TestApp::spawn_app().await;

    // Insert the category record
    let body = create_new_category_sync_packet();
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

    assert_eq!(
        all_category_records.len(),
        1,
        "Expected to have exactly one category record"
    );
    assert_eq!(
        all_sync_records.len(),
        1,
        "Expected to have exactly one sync record"
    );
    assert_eq!(
        all_device_records.len(),
        1,
        "Expected to have exactly one device record"
    );

    let category_record = all_category_records
        .get(0)
        .expect("Expected to have at least one category record");
    let sync_record = all_sync_records
        .get(0)
        .expect("Expected to have at least one sync token");
    let device_sync_state = all_device_records
        .get(0)
        .expect("Expected to have at least one device sync state");

    // Assert that the correct data values got saved
    assert_eq!(
        category_record.name, body.category_deltas[0].name,
        "Asserting the right category name got saved"
    );
    assert_eq!(
        category_record.descriptor, body.category_deltas[0].descriptor,
        "Asserting the right descriptor got saved"
    );
    assert_eq!(
        category_record.sync_token_id, sync_record.id,
        "Checking the category record links to the right sync token record"
    );
    assert_eq!(
        category_record.user_id, sync_record.user_id,
        "Checking the user IDs match (between category record and sync token)"
    );
    assert_eq!(
        sync_record.user_id, device_sync_state.user_id,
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
        1,
        "Checking that only one sync token was sent back"
    );
    assert_eq!(
        response.sync_tokens[0].id.token_id.is_some(),
        true,
        "Checking that the server returned something as the token_id"
    );
    assert_eq!(
        response.sync_tokens[0].id.token_id.unwrap(),
        sync_record.token_id,
        "Checking that the correct token_id was sent back by the server"
    );
    assert_eq!(
        response.sync_tokens[0].id.transient_id, body.category_deltas[0].sync_token.id.transient_id,
        "Checking that the correct transient id was sent back by the server"
    );
    assert_eq!(
        response.sync_tokens[0].last_updated_at.is_some(),
        true,
        "Checking that a last_updated_at is now populated"
    );
    assert_eq!(
        response.sync_tokens[0].last_synced_at.is_some(),
        true,
        "Checking that a last_synced_at is now populated"
    );

    // Teardown
    app.tear_down().await;
}

/// Adds a new category record
#[tokio::test]
async fn edit_existing_category() {
    // Setup
    let app = TestApp::spawn_app().await;

    let original_body = create_new_category_sync_packet();
    let original_response = app
        .send_post("/sync_hub/upload/sync_packet", &original_body, true)
        .await;

    // Assert a successful request
    assert!(original_response.status().is_success());
    assert_ne!(Some(0), original_response.content_length());
    let original_response: InSigSuccess<response_types::SyncPacketReply> =
        app.get_response_json(original_response).await;

    // Edit the category's name and stuff
    let mut edited_body = create_new_category_sync_packet();
    edited_body.category_deltas[0].name = "Category 1 Renamed".to_owned();
    edited_body.category_deltas[0].descriptor = "Descriptor 1 Renamed".to_owned();
    edited_body.category_deltas[0].sync_token = original_response.payload.sync_tokens[0].clone();
    edited_body.device_sync_state = original_response.payload.device_sync_state;

    let response = app
        .send_post("/sync_hub/upload/sync_packet", &edited_body, true)
        .await;

    // Assert a successful request
    assert!(response.status().is_success());
    assert_ne!(Some(0), response.content_length());

    let response: InSigSuccess<response_types::SyncPacketReply> =
        app.get_response_json(response).await;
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

    assert_eq!(
        all_category_records.len(),
        1,
        "Expected to have exactly one category record"
    );
    assert_eq!(
        all_sync_records.len(),
        1,
        "Expected to have exactly one sync record"
    );
    assert_eq!(
        all_device_records.len(),
        1,
        "Expected to have exactly one device record"
    );

    let category_record = all_category_records
        .get(0)
        .expect("Expected to have at least one category record");
    let sync_record = all_sync_records
        .get(0)
        .expect("Expected to have at least one sync token");
    let device_sync_state = all_device_records
        .get(0)
        .expect("Expected to have at least one device sync state");

    // Assert that the correct data values got saved
    assert_eq!(
        category_record.name, edited_body.category_deltas[0].name,
        "Asserting the right category name got saved"
    );
    assert_eq!(
        category_record.descriptor, edited_body.category_deltas[0].descriptor,
        "Asserting the right descriptor got saved"
    );
    assert_eq!(
        category_record.sync_token_id, sync_record.id,
        "Checking the category record links to the right sync token record"
    );
    assert_eq!(
        category_record.user_id, sync_record.user_id,
        "Checking the user IDs match (between category record and sync token)"
    );
    assert_eq!(
        sync_record.user_id, device_sync_state.user_id,
        "Checking the user IDs match (between sync token and device sync state)"
    );
    assert_eq!(
        device_sync_state.client_device_id, edited_body.device_sync_state.client_device_id,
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
        1,
        "Checking that only one sync token was sent back"
    );
    assert_eq!(
        response.sync_tokens[0].id.token_id.is_some(),
        true,
        "Checking that the server returned something as the token_id"
    );
    assert_eq!(
        response.sync_tokens[0].id.token_id.unwrap(),
        sync_record.token_id,
        "Checking that the correct token_id was sent back by the server"
    );
    assert_eq!(
        response.sync_tokens[0].id.transient_id,
        edited_body.category_deltas[0].sync_token.id.transient_id,
        "Checking that the correct transient id was sent back by the server"
    );

    // Teardown
    app.tear_down().await;
}

fn create_new_category_sync_packet() -> SyncPacket {
    insigfig::routers::sync_hub::client_types::SyncPacket {
        category_deltas: vec![CategoryDelta {
            name: "category 1".to_owned(),
            descriptor: "descriptor 1".to_owned(),
            sync_token: ClientSyncToken {
                id: SyncTokenRef {
                    token_id: None,
                    transient_id: Some("a transient ID".to_owned()),
                },
                sync_status: "hasChanges".to_owned(),
                soft_deleted_at: None,
                hard_deleted_at: None,
                last_updated_at: None,
                created_at: chrono::Utc::now(),
                last_synced_at: Some(chrono::Utc::now()),
            },
        }],
        recipe_deltas: vec![],
        device_sync_state: insigfig::routers::sync_hub::client_types::ClientDeviceSyncState {
            client_device_id: uuid::Uuid::new_v4(),
            server_device_id: None,
            last_synced_at: None,
        },
    }
}
