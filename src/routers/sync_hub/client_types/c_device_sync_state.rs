use chrono::{DateTime, FixedOffset};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::schema;

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientDeviceSyncState {
    pub device_id: Option<Uuid>,
    pub last_synced_at: Option<DateTime<FixedOffset>>,
}

impl From<schema::device_sync_state::Model> for ClientDeviceSyncState {
    fn from(value: schema::device_sync_state::Model) -> Self {
        ClientDeviceSyncState {
            device_id: Some(value.device_id),
            last_synced_at: value.last_synced_at,
        }
    }
}
