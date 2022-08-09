table! {
    users (uid) {
        uid -> Varchar,
        name -> Varchar,
        email_verified -> Nullable<Bool>,
        display_name -> Nullable<Varchar>,
        phone_number -> Nullable<Varchar>,
    }
}
