use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CategoryRecord {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub sync_token_id: i32,
    pub user_id: String,
    pub name: String,
    pub descriptor: String,
}
