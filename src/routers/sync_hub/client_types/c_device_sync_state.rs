use chrono::{DateTime, FixedOffset};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::old_schema;

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientDeviceSyncState {
    pub client_device_id: Uuid,
    pub server_device_id: Option<Uuid>,
    pub last_synced_at: Option<DateTime<FixedOffset>>,
}

impl From<old_schema::device_sync_state::Model> for ClientDeviceSyncState {
    fn from(value: old_schema::device_sync_state::Model) -> Self {
        ClientDeviceSyncState {
            client_device_id: value.client_device_id,
            server_device_id: Some(value.server_device_id),
            last_synced_at: value.last_synced_at,
        }
    }
}
