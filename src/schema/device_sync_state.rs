use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct DeviceSyncState {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub user_id: String,
    pub server_device_id: Uuid,
    pub client_device_id: Uuid,
    pub last_synced_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}
