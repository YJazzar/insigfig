use diesel::prelude::*;
use shadow::create_shadow;
use crate::models;

type DbError = Box<dyn std::error::Error + Send + Sync>;

/// Run query using Diesel to find user by uid and return it.
pub fn find_user_by_uid(
    uid: String,
    conn: &PgConnection,
) -> Result<Option<models::User>, DbError> {
    use crate::schema::users::dsl::*;

    let user = users
        .filter(id.eq(&uid))
        .first::<models::User>(conn)
        .optional()?;

    Ok(user)
}

#[create_shadow ( Output = "test" ) ]
#[allow(dead_code)]
fn test(t: &mut String, arr: Vec<String>) {
    println!("{}", t);
}


// /// Run query using Diesel to insert a new database row and return the result.
// pub fn insert_new_user(
//     // prevent collision with `name` column imported inside the function
//     nm: &str,
//     conn: &PgConnection,
// ) -> Result<models::User, DbError> {
//     // It is common when using Diesel with Actix Web to import schema-related
//     // modules inside a function's scope (rather than the normal module's scope)
//     // to prevent import collisions and namespace pollution.
//     use crate::schema::users::dsl::*;
//
//     let new_user = models::User {
//         id: Uuid::new_v4().to_string(),
//         name: nm.to_owned(),
//     };
//
//     diesel::insert_into(users).values(&new_user).execute(conn)?;
//
//     Ok(new_user)
// }