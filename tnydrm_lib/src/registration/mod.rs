

use actix_web::{get, web, HttpResponse, Responder, Error};
use diesel::PgConnection;
use crate::{router::ApplicationRouter, database_setup::DbPoolConnections};

use diesel::prelude::*;

mod models;

pub struct UserRegistrationRouter();
impl ApplicationRouter for UserRegistrationRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(get_user);
    }
}


/// Finds user by UID.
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
    .map_err(actix_web::error::ErrorInternalServerError)?;

    if let Some(user) = user {
        Ok(HttpResponse::Ok().json(user))
    } else {
        let res = HttpResponse::NotFound().body(format!("No user found with uid: {copy}"));
        Ok(res)
    }
}

type DbError = Box<dyn std::error::Error + Send + Sync>;

/// Run query using Diesel to find user by uid and return it.
pub fn find_user_by_uid(user_id: String, conn: &PgConnection) -> Result<Option<models::User>, DbError> {
    use crate::schema::users::dsl::*;

    let user = users.filter(uid.eq(&user_id)).first::<models::User>(conn).optional()?;

    Ok(user)
}
