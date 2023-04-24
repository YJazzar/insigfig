use actix_web::web;

use super::sync_types::SyncPacket;

pub fn sync_records(recipe: web::Json<SyncPacket>) {
    println!("The record: {:#?}", recipe)
}
