
use serde::{Deserialize, Serialize};

use crate::schema::users;


#[derive(Debug, Clone, Queryable, Serialize, Deserialize, Insertable)]
pub struct User {
    pub uid: String,
    pub name: String,
    pub email_verified: Option<bool>,
    pub display_name: Option<String>,
    pub phone_number: Option<String>,
}