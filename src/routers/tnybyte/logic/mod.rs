use actix_web::web;

use self::request_types::RecipeRecord;

pub mod request_types;

pub fn sync_recipe_data(recipe: web::Json<RecipeRecord>) {
    println!("The record: {:#?}", recipe)
}
