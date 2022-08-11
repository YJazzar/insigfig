table! {
    users (uid) {
        uid -> Varchar,
        email -> Varchar,
        email_verified -> Nullable<Bool>,
        display_name -> Nullable<Varchar>,
        phone_number -> Nullable<Varchar>,
    }
}
