use super::ClientSyncToken;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AssetDelta {
    pub caption: String,
    pub local_file_url: String,
    pub original_identifier: Option<String>, 
    pub asset_type: String,
    pub src_server_device_id: Uuid,
    pub sync_token: ClientSyncToken,
}

impl AssetDelta {}

