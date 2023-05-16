use chrono::{DateTime, FixedOffset};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::schema;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientSyncToken {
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

impl From<schema::sync_token::Model> for ClientSyncToken {
    fn from(value: schema::sync_token::Model) -> Self {
        ClientSyncToken {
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