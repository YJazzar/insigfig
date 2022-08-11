use crate::authentication::AuthClaims;
use crate::database_setup::DbError;
use crate::errors::TnyError;
use crate::{database_setup::DbPoolConnections, router::ApplicationRouter};
use actix_web::{get, post, web, Error, HttpResponse};
use diesel::PgConnection;

use diesel::prelude::*;

mod models;
mod register_user;

pub struct UserRegistrationRouter();
impl ApplicationRouter for UserRegistrationRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(get_user);
        configurator.service(register_user::post_user);
    }
}

/// Finds user by UID and returns all info known about the user
#[get("/user/{user_id}")]
pub async fn get_user(pool: web::Data<DbPoolConnections>, user_uid: web::Path<String>) -> Result<HttpResponse, Error> {
    let user_uid = user_uid.into_inner();
    let copy = user_uid.clone();
    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
    let user = web::block(move || {
        let conn = pool.get()?;
        find_user_by_uid(user_uid, &conn)
    })
    .await?
    .map_err(TnyError::from_err)?;

    if let Some(user) = user {
        Ok(HttpResponse::Ok().json(user))
    } else {
        Err(TnyError::from_msg(format!("No user found with uid: {copy}")))?
    }
}

/// Run query using Diesel to find user by uid and return it.
pub fn find_user_by_uid(user_id: String, conn: &PgConnection) -> Result<Option<models::User>, DbError> {
    use crate::schema::users::dsl::*;

    let user = users.filter(uid.eq(&user_id)).first::<models::User>(conn).optional()?;

    Ok(user)
}
