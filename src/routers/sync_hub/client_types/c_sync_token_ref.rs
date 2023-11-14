use serde::{Deserialize, Serialize};
use uuid::Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncTokenRef {
    /// the server ID as recorded by the client (if available)
    pub token_id: Option<Uuid>,
    /// A temporary ID sent by the client if the server ID is not available
    pub transient_id: Option<String>,
}
