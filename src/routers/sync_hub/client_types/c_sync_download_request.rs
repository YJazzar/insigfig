use serde::{Deserialize, Serialize};

use super::ClientDeviceSyncState;

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientSyncDownloadRequest {
    pub device_sync_state: ClientDeviceSyncState,
    pub data_type: SyncDownloadRequestType,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum SyncDownloadRequestType {
    #[default]
    Unknown,
    All,
    Recipe,
    Photos,
    MoneyTransactions,
}
