table! {
    users (id) {
        id -> Uuid,
        username -> Text,
        name -> Text,
        password -> Text,
        created_at -> Timestamptz,
        updated_at -> Timestamptz,
    }
}
