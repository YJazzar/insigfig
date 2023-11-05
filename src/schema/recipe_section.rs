use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]

pub struct RecipeSection {
    #[serde(skip_deserializing)]
    pub id: i32,
    pub recipe_id: i32,
    pub index: i32,
    pub title: Option<String>,
}
