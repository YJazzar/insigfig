

pub mod ResponseTypes {
    use serde::{Deserialize, Serialize};
    use crate::routers::sync_hub::client_types::ClientTypes::{ClientDeviceSyncState, ClientSyncToken};


    #[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
    #[serde(rename_all = "camelCase")]
    pub struct SyncPacketReply {
        pub device_sync_state: ClientDeviceSyncState,
        pub sync_tokens: Vec<ClientSyncToken>,
        pub perf: Option<TimedResponse>,
    }
    #[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
    pub struct TimedResponse {
        pub recipe_duration: std::time::Duration,
        pub category_duration: std::time::Duration,
        pub device_duration: std::time::Duration,
    }
}
