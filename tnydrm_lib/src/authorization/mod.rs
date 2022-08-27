use actix_web::{cookie::Cookie, post, web, HttpResponse};
use diesel::PgConnection;
use serde::{Deserialize, Serialize};

use crate::{
    database_setup::{DbError, DbPoolConnections},
    errors::TnyError,
    router::ApplicationRouter,
};

pub struct AuthorizationRouter();
impl ApplicationRouter for AuthorizationRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(login);
    }
}

#[derive(Debug, Serialize, Deserialize, Clone, Queryable)]
pub struct UserLogin {
    pub username: String,
    pub password: String,
}

/// Finds user by UID.
#[post("/login")]
pub async fn login(pool: web::Data<DbPoolConnections>, user: web::Json<UserLogin>) -> Result<HttpResponse, TnyError> {
    // First make sure the username and password pair exist

    tracing::info!("passed thingies: {:#?}", user);

    let username_requested = user.password.to_owned();
    let users_found: Vec<UserLogin> = web::block(move || {
        let conn = pool.get()?;
        check_username_password3(&conn, username_requested)
    })
    .await
    .map_err(TnyError::from_display)?
    .map_err(TnyError::from_err)?;

    let password_found = match users_found.get(0) {
        Some(login_info) => &login_info.password,
        None => return Err(TnyError::from_msg("No password found for user".to_owned())),
    };

    if password_found != &user.password {
        return Err(TnyError::from_msg("Incorrect username or password".to_owned()));
    }

    Ok(HttpResponse::Ok().cookie(generate_new_session_cookie()).body("yay"))
}

/// Run query using Diesel to find user by uid and return it.
pub fn check_username_password3(conn: &PgConnection, username_lookup: String) -> Result<Vec<UserLogin>, DbError> {
    use crate::diesel::*;
    use crate::schema::users::dsl::*;

    let users_found = users
        .select((username, password))
        .filter(username.eq(username_lookup))
        .load::<UserLogin>(conn)?;

    Ok(users_found)
}

pub fn generate_new_session_cookie<'a>() -> Cookie<'a> {
    Cookie::build("tny_lil_secret", "something here")
        .secure(true)
        .http_only(true)
        .finish()
}
