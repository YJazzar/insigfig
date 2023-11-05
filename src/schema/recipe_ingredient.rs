use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]

pub struct RecipeIngredient {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub recipe_id: i32,
    pub user_id: String,
    pub index: i32,
    pub amount: Option<String>,
    pub category_ref: Option<i32>,
}
