use crate::database_setup::DbError;
use crate::errors::TnyError;
use crate::security::password::{compute_password_hash, validate_credentials};
use crate::{database_setup::DbPoolConnections, router::ApplicationRouter};

use super::models::User;
use actix_session::Session;
use actix_web::{get, post, web, Error, HttpResponse};
use aws_sdk_s3::Client;
use diesel::{insert_into, PgConnection, RunQueryDsl};
use serde::Deserialize;

use diesel::prelude::*;
use uuid::Uuid;

pub struct UserRegistrationRouter();
impl ApplicationRouter for UserRegistrationRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(get_user); // TODO: Turn this off, or restrict the info it returns
        configurator.service(user_signup);
        configurator.service(user_login);
    }
}

/// Finds user by UID and returns all info known about the user
#[get("/user/{user_id}")]
pub async fn get_user(
    pool: web::Data<DbPoolConnections>,
    user_uid: web::Path<String>,
    session: Session,
) -> Result<HttpResponse, Error> {
    // Err(TnyError::from_display(format!("{:#?}", req.cookies())))?;

    let uid = if let Some(user_id_found) = session.get::<Uuid>("user_id").map_err(TnyError::from_display)? {
        user_id_found.to_string()
    } else {
        String::from("not found")
    };

    if uid != user_uid.to_owned() {
        Err(TnyError::from_msg(format!(
            "You cannot get info for other users! {:#?} vs {:#?}",
            uid, user_uid
        )))?
    }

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
pub fn find_user_by_uid(user_id: String, conn: &PgConnection) -> Result<Option<User>, DbError> {
    use crate::schema::users::dsl::*;

    let user = users.filter(uid.eq(&user_id)).first::<User>(conn).optional()?;

    Ok(user)
}

#[derive(Debug, Clone, Deserialize)]
pub struct UserSignUp {
    pub username: String,
    pub password: String,
    pub email: String,
    pub display_name: Option<String>,
    pub phone_number: Option<String>,
}

/// Finds user by UID.
#[post("/user/signup")]
pub async fn user_signup(
    pool: web::Data<DbPoolConnections>,
    new_user: web::Json<UserSignUp>,
    blob: web::Data<Client>,
) -> Result<HttpResponse, Error> {
    // TODO: Check the username doesn't collide (right now the database throws an error and the client can see the username is already taken, which might be okay)

    let hashed_password = compute_password_hash(new_user.password.clone()).map_err(TnyError::from_display)?;
    let user_to_insert = User {
        uid: Uuid::new_v4().to_string(),
        username: new_user.username.clone(),
        password_hash: hashed_password,
        email: new_user.email.clone(),
        display_name: new_user.display_name.clone(),
        phone_number: new_user.phone_number.clone(),
    };

    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
    let user = web::block(move || {
        use crate::schema::users::dsl::*;
        let conn = pool.get()?;
        let result = insert_into(users).values(&user_to_insert).execute(&conn)?;
        match result {
            1 => Ok(true),
            _ => Ok(false),
        }
    })
    .await?
    .map_err(TnyError::from_err)?;

    if !user {
        return Ok(HttpResponse::Forbidden().body(format!("{{ \"status\": false, \"reason\": \"User will not be created\" }}")));
    }

    // TODO: Run any hooks that need to run when a user is created here
    // if let Some(user) = user {
    //     // create a new bucket for the user
    //     let response = blob.create_bucket().bucket(&copy_uid).send().await;
    //     response.map_err(TnyError::from_display)?;

    //     Ok(HttpResponse::Ok().json(user))
    // } else {
    //     let res = HttpResponse::NotFound().body(format!("No user found with uid: {copy_uid}"));
    //     Ok(res)
    // }
    let res = HttpResponse::Ok().body(format!("{{ \"status\": true, \"reason\": \"User created!\" }}"));
    Ok(res)
}

#[derive(Debug, Clone, Deserialize)]
pub struct LoginRequest {
    pub username: String,
    pub password: String,
}

/// Finds user by UID.
#[post("/user/login")]
pub async fn user_login(
    pool: web::Data<DbPoolConnections>,
    user_claims: web::Json<LoginRequest>,
    session: Session,
) -> Result<HttpResponse, Error> {
    let uid = validate_credentials(user_claims.username.clone(), user_claims.password.clone(), pool)
        .await
        .map_err(TnyError::from_display)?;

    session.renew(); // TODO: test this line; logging in a second time doesn't invalidate the first login cookie
    session.insert("user_id", uid.clone()).map_err(TnyError::from_display)?;
    let res = HttpResponse::Ok().body(format!(
        "{{ \"status\": true, \"reason\": \"User {:#?} is logged in now!\" }}",
        uid
    ));
    Ok(res)
}
