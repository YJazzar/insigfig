use super::ClientTypes::ClientSyncToken;
use serde::{Deserialize, Serialize};
use uuid::Uuid;

pub type CategoryReference = Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CategoryDelta {
    pub name: String,
    pub descriptor: String,
    pub sync_token: ClientSyncToken,
}
