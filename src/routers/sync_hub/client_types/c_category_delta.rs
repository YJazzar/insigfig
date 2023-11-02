use crate::old_schema;

use super::ClientSyncToken;
use serde::{Deserialize, Serialize};

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CategoryDelta {
    pub name: String,
    pub descriptor: String,
    pub sync_token: ClientSyncToken,
}

impl CategoryDelta {
    /// Given a category model, this function will use passed linked sync_token
    /// and convert it to the client equivalent object
    pub fn from_model(
        category: &old_schema::category_record::Model,
        sync_token: old_schema::sync_token::Model,
    ) -> CategoryDelta {
        CategoryDelta {
            name: category.name.to_owned(),
            descriptor: category.descriptor.to_owned(),
            sync_token: super::ClientSyncToken::from_model(&sync_token, None),
        }
    }
}
