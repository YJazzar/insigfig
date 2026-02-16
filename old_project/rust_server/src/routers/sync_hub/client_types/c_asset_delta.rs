use crate::file_server::asset_descriptor::AssetDescriptor;

use super::ClientSyncToken;
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AssetDelta {
    pub caption: Option<String>,
    pub file_name: String,
    pub video_duration: Option<f64>,
    pub asset_creation_date: Option<DateTime<Utc>>,
    pub asset_modification_date: Option<DateTime<Utc>>,
    pub original_identifier: String,
    pub asset_type: String,
    pub asset_descriptor: AssetDescriptor,
    pub src_server_device_id: Uuid,
    pub sync_token: ClientSyncToken,
}
impl AssetDelta {}
