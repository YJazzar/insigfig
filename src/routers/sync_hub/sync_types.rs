use chrono::{DateTime, FixedOffset};
use config::ValueKind;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::schema;

type CategoryReference = Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncPacketReply {
    pub device_sync_state: DeviceSyncState,
    pub sync_tokens: Vec<SyncToken>,
    pub perf: Option<TimedResponse>,
}

impl From<schema::device_sync_state::Model> for DeviceSyncState {
    fn from(value: schema::device_sync_state::Model) -> Self {
        DeviceSyncState {
            client_device_id: value.client_device_id,
            server_device_id: Some(value.server_device_id),
            last_synced_at: Some(value.last_synced_at),
        }
    }
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TimedResponse {
    pub recipe_duration: std::time::Duration,
    pub category_duration: std::time::Duration,
    pub device_duration: std::time::Duration,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncPacket {
    pub device_sync_state: DeviceSyncState,
    pub recipe_deltas: Vec<RecipeDelta>,
    pub category_deltas: Vec<CategoryDelta>,
}

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceSyncState {
    pub client_device_id: Uuid,
    pub server_device_id: Option<Uuid>,
    pub last_synced_at: Option<DateTime<FixedOffset>>,
}

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RecipeDelta {
    pub title: Option<String>,
    pub category: Option<CategoryReference>,
    pub ingredients: Option<Vec<Ingredient>>,
    pub sections: Option<Vec<Section>>,
    pub sync_token: SyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CategoryDelta {
    pub name: String,
    pub descriptor: String,
    pub sync_token: SyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncToken {
    pub server_id: Option<Uuid>,
    pub sync_status: String,
    pub client_id: Uuid,

    // #[serde(with = "serialize_iso8601")]
    pub created_at: DateTime<FixedOffset>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub soft_deleted_at: Option<DateTime<FixedOffset>>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub hard_deleted_at: Option<DateTime<FixedOffset>>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub last_synced_at: Option<DateTime<FixedOffset>>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub last_updated_at: Option<DateTime<FixedOffset>>,
}

impl From<schema::sync_token::Model> for SyncToken {
    fn from(value: schema::sync_token::Model) -> Self {
        SyncToken {
            server_id: Some(value.server_id),
            sync_status: value.sync_status,
            client_id: value.client_id,
            created_at: value.created_at,
            soft_deleted_at: value.soft_deleted_at,
            hard_deleted_at: value.hard_deleted_at,
            last_synced_at: Some(value.last_synced_at),
            last_updated_at: Some(value.last_updated_at),
        }
    }
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Ingredient {
    pub amount: String,
    pub category: CategoryReference,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Section {
    pub title: Option<String>,
    pub steps: Vec<Step>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Step {
    pub instruction: Option<String>,
}
