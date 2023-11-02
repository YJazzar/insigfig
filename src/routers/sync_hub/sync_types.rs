use std::collections::{HashMap, HashSet};

use sea_orm::DatabaseConnection;
use uuid::Uuid;

use crate::old_schema;

use super::client_types::{self};

pub struct SyncRecordParams<'a> {
    pub user_id: String,
    pub device_id: i32,
    pub db: &'a DatabaseConnection,
    pub record_ref_map: HashMap<String, Uuid>,
}

pub struct UpdatedRecordRequestParams<'a> {
    pub user_id: String,
    pub device_state: old_schema::device_sync_state::Model,
    pub db: &'a DatabaseConnection,
    pub response_cache: SyncPacketCache,
}

/// A struct used when the server is creating a SyncPacket. It helps map out records to avoid duplicates
pub struct SyncPacketCache {
    // Must keep a map of category deltas to make it easier to check if a category has already been added or not
    category_index: HashSet<Uuid>,
    category_deltas: Vec<client_types::CategoryDelta>,
    recipe_deltas: Vec<client_types::RecipeDelta>,
}
impl SyncPacketCache {
    pub fn new() -> SyncPacketCache {
        SyncPacketCache {
            category_index: HashSet::new(),
            category_deltas: Vec::new(),
            recipe_deltas: Vec::new(),
        }
    }

    pub fn add_category(&mut self, category: client_types::CategoryDelta) {
        if let Some(token_id) = category.sync_token.id.token_id {
            if !self.category_index.contains(&token_id) {
                self.category_index.insert(token_id);
                self.category_deltas.push(category);
            }
        }
    }

    pub fn add_recipe(&mut self, recipe: client_types::RecipeDelta) {
        self.recipe_deltas.push(recipe)
    }

    pub fn convert_to_packet(
        self,
        device_state: old_schema::device_sync_state::Model,
    ) -> client_types::SyncPacket {
        client_types::SyncPacket {
            device_sync_state: device_state.into(),
            recipe_deltas: self.recipe_deltas,
            category_deltas: self.category_deltas,
        }
    }
}
