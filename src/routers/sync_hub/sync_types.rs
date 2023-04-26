use chrono::{DateTime, Utc, FixedOffset};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::utils::misc::{serialize_iso8601, serialize_iso8601_optional};

type CategoryReference = Uuid;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncPacket {
    pub recipe_deltas: Vec<RecipeDelta>,
    pub category_deltas: Vec<CategoryDelta>,
}

/// The RecipeRecord, as defined by the iOS client
#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RecipeDelta {
    pub title: Option<String>,
    pub category: Option<CategoryReference>,
    pub ingredients: Option<Vec<Ingredient>>,
    pub sections: Option<Vec<Section>>,
    pub sync_token: SyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CategoryDelta {
    pub name: String,
    pub descriptor: String,
    pub sync_token: SyncToken,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncToken {
    pub server_id: Option<Uuid>,
    pub sync_status: String,
    pub client_id: Uuid,

    // #[serde(with = "serialize_iso8601")]
    pub created_at: DateTime<FixedOffset>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub deleted_at: Option<DateTime<FixedOffset>>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub last_synced_at: Option<DateTime<FixedOffset>>,
    // #[serde(default)]
    // #[serde(with = "serialize_iso8601_optional")]
    pub last_updated_at: Option<DateTime<FixedOffset>>,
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
    pub title: String,
    pub steps: Vec<Step>,
}

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Step {
    pub instruction: String,
}
