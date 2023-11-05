use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RecipeRecord {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub sync_token_id: i32,
    pub user_id: String,
    pub title: Option<String>,
    pub category_ref: Option<i32>,
}
