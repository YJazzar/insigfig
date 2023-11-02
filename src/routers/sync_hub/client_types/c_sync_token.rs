use chrono::{DateTime, FixedOffset};
use serde::{Deserialize, Serialize};

use crate::old_schema;

use super::c_sync_token_ref::SyncTokenRef;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ClientSyncToken {
    pub id: SyncTokenRef,
    pub sync_status: String,

    // #[serde(with = "serialize_iso8601")]
    pub created_at: DateTime<FixedOffset>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub soft_deleted_at: Option<DateTime<FixedOffset>>,
    pub hard_deleted_at: Option<DateTime<FixedOffset>>,
    pub last_synced_at: Option<DateTime<FixedOffset>>,
    pub last_updated_at: Option<DateTime<FixedOffset>>,
}
impl ClientSyncToken {
    pub fn from_model(value: &old_schema::sync_token::Model, transient_id: Option<String>) -> Self {
        println!("TOKEN_IDDDDD: {}", value.token_id);
        ClientSyncToken {
            id: SyncTokenRef {
                token_id: Some(value.token_id),
                transient_id,
            },
            sync_status: value.sync_status.to_owned(),
            created_at: value.created_at,
            soft_deleted_at: value.soft_deleted_at,
            hard_deleted_at: value.hard_deleted_at,
            last_synced_at: Some(value.last_synced_at),
            last_updated_at: Some(value.last_updated_at),
        }
    }
}

// impl From<schema::sync_token::Model> for ClientSyncToken {
//     fn from(value: schema::sync_token::Model) -> Self {
//         ClientSyncToken {
//             id: SyncTokenRef {
//                 token_id: Some(value.token_id),
//                 transient_id: None,
//             },
//             sync_status: value.sync_status,
//             created_at: value.created_at,
//             soft_deleted_at: value.soft_deleted_at,
//             hard_deleted_at: value.hard_deleted_at,
//             last_synced_at: Some(value.last_synced_at),
//             last_updated_at: Some(value.last_updated_at),
//         }
//     }
// }
