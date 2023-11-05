use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct TnydrmAsset {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub user_id: String,
    pub server_path: String,
    pub device_path: String,
    pub device_file_name: String,
    pub file_size: i64,
    pub tags: Vec<String>,
    pub time_created: DateTime<Utc>,
}
