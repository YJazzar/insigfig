use crate::database_setup::DbError;
use crate::errors::TnyError;
use crate::{database_setup::DbPoolConnections, router::ApplicationRouter};

use actix_web::{get, post, web, Error, HttpResponse};
use aws_sdk_s3::Client;
use diesel::{insert_into, PgConnection, RunQueryDsl};

use crate::registration::models::User;

use diesel::prelude::*;

mod models;

pub struct UserRegistrationRouter();
impl ApplicationRouter for UserRegistrationRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(get_user);
        configurator.service(post_user);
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

/// Finds user by UID.
#[post("/user")]
pub async fn post_user(
    pool: web::Data<DbPoolConnections>,
    new_user: web::Json<User>,
    blob: web::Data<Client>,
) -> Result<HttpResponse, Error> {
    let copy_uid = new_user.uid.to_owned();

    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
    let user = web::block(move || {
        let conn = pool.get()?;
        insert_new_user(new_user.to_owned(), &conn)
    })
    .await?
    .map_err(TnyError::from_err)?;

    if let Some(user) = user {
        // create a new bucket for the user
        let response = blob.create_bucket().bucket(&copy_uid).send().await;
        response.map_err(TnyError::from_display)?;

        Ok(HttpResponse::Ok().json(user))
    } else {
        let res = HttpResponse::NotFound().body(format!("No user found with uid: {copy_uid}"));
        Ok(res)
    }
}

/// Run query using Diesel to find user by uid and return it.
pub fn insert_new_user(new_user: User, conn: &PgConnection) -> Result<Option<usize>, DbError> {
    use crate::schema::users::dsl::*;
    let result = insert_into(users).values(&new_user).execute(conn)?;
    Ok(Some(result))
}
