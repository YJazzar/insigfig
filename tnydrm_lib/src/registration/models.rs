use serde::{Deserialize, Serialize};
use shadow::shadow_gen;

use crate::schema::users;

#[shadow_gen(Output = "./UserModel.d.ts")]
#[derive(Debug, Clone, Queryable, Serialize, Deserialize, Insertable)]
pub struct User {
    pub uid: String,
    pub username: String,
    pub password: String,
    pub email: String,
    pub email_verified: Option<bool>,
    pub display_name: Option<String>,
    pub phone_number: Option<String>,
}
