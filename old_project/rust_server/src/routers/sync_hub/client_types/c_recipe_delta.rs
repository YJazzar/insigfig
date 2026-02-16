use super::{ClientSyncToken, SyncTokenRef};
use serde::{Deserialize, Serialize};

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RecipeDelta {
    pub title: Option<String>,
    pub thumbnail: Option<SyncTokenRef>,
    pub assets: Vec<SyncTokenRef>,
    pub category: Option<SyncTokenRef>,
    pub ingredients: Vec<Ingredient>,
    pub sections: Vec<Section>,
    pub sync_token: ClientSyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Ingredient {
    pub amount: String,
    pub category: SyncTokenRef,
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
