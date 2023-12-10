use crate::file_server::asset_descriptor::AssetDescriptor;

use super::ClientSyncToken;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AssetDelta {
    pub caption: String,
    pub file_name: String,
    pub original_identifier: Option<String>,
    pub asset_type: String,
    pub asset_descriptor: AssetDescriptor,
    pub src_server_device_id: Uuid,
    pub sync_token: ClientSyncToken,
}
impl AssetDelta {}
