use actix_web::{
    post,
    web::{self, Data},
    HttpRequest,
};
use sea_orm::DatabaseConnection;

use crate::{
    authentication::authenticator,
    routers::tnybyte::logic::{request_types::RecipeRecord, sync_recipe_data},
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

mod logic;

pub fn tnybyte_router(configurator: &mut web::ServiceConfig) {
    configurator.service(sync_recipe);
}

#[post("tnybyte/sync_recipe")]
async fn sync_recipe(
    req: HttpRequest,
    recipe_record: web::Json<RecipeRecord>,
    db: Data<DatabaseConnection>,
) -> Result<InSigSuccess, InSigError> {
    // let user_id = match authenticator::get_user(&req).await {
    //     Ok(user) => user.get_id(),
    //     Err(err) => Err(err)?, // String::from("no_user"),
    // };

    sync_recipe_data(recipe_record);

    Ok(InSigSuccess::new(
        serde_json::to_string_pretty("{}").unwrap(),
    ))
}
