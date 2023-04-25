use actix_web::web::{self};
use sea_orm::DatabaseConnection;

use super::sync_types;

pub fn sync_records(sync_packet: web::Json<sync_types::SyncPacket>, db: &DatabaseConnection) {
    println!("The record: {:#?}", sync_packet);

    // add/update category records based on the category deltas
    for category_delta in sync_packet.category_deltas.iter() {
        process_category_delta(category_delta, db);
    }

    // add/update recipe records based on the recipe deltas
    for recipe_delta in sync_packet.recipe_deltas.iter() {
        process_recipe_delta(recipe_delta, db);
    }
}

fn process_category_delta(category_delta: &sync_types::CategoryDelta, db: &DatabaseConnection) {

}

fn process_recipe_delta(recipe_delta: &sync_types::RecipeDelta, db: &DatabaseConnection) {

}