use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SyncToken {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub user_id: String,
    pub token_id: Uuid,
    pub synced_by_device_id: Option<i32>,
    pub sync_status: String,
    pub last_synced_at: DateTime<Utc>,
    pub last_updated_at: DateTime<Utc>,
    pub created_at: DateTime<Utc>,
    pub soft_deleted_at: Option<DateTime<Utc>>,
    pub hard_deleted_at: Option<DateTime<Utc>>,
}
