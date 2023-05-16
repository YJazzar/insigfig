use super::ClientTypes::{CategoryReference, ClientSyncToken};
use serde::{Deserialize, Serialize};

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RecipeDelta {
    pub title: Option<String>,
    pub category: Option<CategoryReference>,
    pub ingredients: Option<Vec<Ingredient>>,
    pub sections: Option<Vec<Section>>,
    pub sync_token: ClientSyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Ingredient {
    pub amount: String,
    pub category: CategoryReference,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Section {
    pub title: Option<String>,
    pub steps: Vec<Step>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Step {
    pub instruction: Option<String>,
}
