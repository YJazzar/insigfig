use actix_web::{web, Error};
use argon2::password_hash::SaltString;
use argon2::PasswordHash;
use argon2::PasswordVerifier;
use argon2::{Algorithm, Argon2, Params, PasswordHasher, Version};
use serde::{Deserialize, Serialize};

use crate::{database_setup::DbPoolConnections, errors::TnyError};

// const SESSION_KEY: &str = "ourlilsecret";

#[derive(Debug, Clone, Queryable, Serialize, Deserialize)]
pub struct UserCredentials {
    uid: String,
    password_hash: String,
}

// Used whenever a user is trying to login. Should return the user id (uid) if the action was successful
pub async fn validate_credentials(
    claimed_username: String,
    claimed_password: String,
    pool: web::Data<DbPoolConnections>,
) -> Result<String, Error> {
    let user_creds = get_user_credentials(claimed_username, pool).await?;

    // TODO: Move the hashing things into a tokio::task::spawn_blocking since they may take a while
    let expected_password_hash = PasswordHash::new(&user_creds.password_hash).map_err(TnyError::from_display)?;

    Argon2::default()
        .verify_password(claimed_password.as_bytes(), &expected_password_hash)
        .map_err(TnyError::from_display)?;

    Ok(user_creds.uid)
}

async fn get_user_credentials(claimed_username: String, pool: web::Data<DbPoolConnections>) -> Result<UserCredentials, Error> {
    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
    let user = web::block(move || {
        let conn = pool.get()?;
        use crate::schema::users::dsl::*;
        use diesel::*;

        let user = users
            .select((uid, password_hash))
            .filter(username.eq(claimed_username))
            .first::<UserCredentials>(&conn)
            .optional()?;
        Ok(user)
    })
    .await?
    .map_err(TnyError::from_err)?;

    match user {
        Some(user_creds) => return Ok(user_creds),
        None => return Err(TnyError::from_msg("Unknown username.".to_owned()).into()),
    };
}

// Run query using Diesel to find user by uid and return it.
// pub fn find_user_by_uid(user_id: String, conn: &PgConnection) -> Result<Option<models::User>, DbError> {

// }

pub fn compute_password_hash(password: String) -> Result<String, anyhow::Error> {
    let salt = SaltString::generate(&mut rand::thread_rng());
    let password_hash = Argon2::new(Algorithm::Argon2id, Version::V0x13, Params::new(15000, 2, 1, None).unwrap())
        .hash_password(password.as_bytes(), &salt)?
        .to_string();
    Ok(password_hash)
}
