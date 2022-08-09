use actix_web::{post, web, Error, HttpResponse};
use diesel::{insert_into, PgConnection, RunQueryDsl};

use crate::{database_setup::DbPoolConnections, registration::models::User};

/// Finds user by UID.
#[post("/user")]
pub async fn post_user(pool: web::Data<DbPoolConnections>, new_user: web::Json<User>) -> Result<HttpResponse, Error> {
    let copy_uid = new_user.uid.clone();

    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
    let user = web::block(move || {
        let conn = pool.get()?;
        insert_new_user(new_user.to_owned(), &conn)
    })
    .await?
    .map_err(actix_web::error::ErrorInternalServerError)?;

    if let Some(user) = user {
        Ok(HttpResponse::Ok().json(user))
    } else {
        let res = HttpResponse::NotFound().body(format!("No user found with uid: {copy_uid}"));
        Ok(res)
    }
}

type DbError = Box<dyn std::error::Error + Send + Sync>;

/// Run query using Diesel to find user by uid and return it.
pub fn insert_new_user(new_user: User, conn: &PgConnection) -> Result<Option<usize>, DbError> {
    use crate::schema::users::dsl::*;

    let result = insert_into(users).values(&new_user).execute(conn)?;
    // let user = users.filter(uid.eq(&user_id)).first::<models::User>(conn).optional()?;

    Ok(Some(result))
}
