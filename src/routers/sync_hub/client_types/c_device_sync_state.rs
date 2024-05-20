use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::schema::device_sync_state::DeviceSyncState;

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientDeviceSyncState {
    pub client_device_id: Uuid,
    pub server_device_id: Option<Uuid>,
    pub last_synced_at: Option<DateTime<Utc>>,
    pub fetch_all_records_since_last_synced_at: bool,
}

impl From<DeviceSyncState> for ClientDeviceSyncState {
    fn from(value: DeviceSyncState) -> Self {
        ClientDeviceSyncState {
            client_device_id: value.client_device_id,
            server_device_id: Some(value.server_device_id),
            last_synced_at: Some(value.last_synced_at),
            fetch_all_records_since_last_synced_at: false, // The client controls the source of truth for this flag
        }
    }
}
