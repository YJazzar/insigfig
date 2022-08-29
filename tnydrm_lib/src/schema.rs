table! {
    users (uid) {
        uid -> Varchar,
        username -> Varchar,
        password_hash -> Varchar,
        email -> Varchar,
        display_name -> Nullable<Varchar>,
        phone_number -> Nullable<Varchar>,
    }
}
