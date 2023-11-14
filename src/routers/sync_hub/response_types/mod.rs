use crate::routers::sync_hub::client_types::{ClientDeviceSyncState, ClientSyncToken};
use serde::{Deserialize, Serialize};

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncPacketReply {
    pub device_sync_state: ClientDeviceSyncState,

    /// Stores any sync tokens that should be passed back (specifically for a record that was just sent from the client and was saved into the db)
    /// The SyncToken will be used by the client to confirm that the server did indeed receive it successfully
    pub sync_tokens: Vec<ClientSyncToken>,
    pub perf: Option<TimedResponse>,
}
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TimedResponse {
    pub recipe_duration: std::time::Duration,
    pub category_duration: std::time::Duration,
    pub device_duration: std::time::Duration,
}
