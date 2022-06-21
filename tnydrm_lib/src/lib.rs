
#[cfg(test)]
mod tests {
    #[test]
    fn it_works() {
        let result = 2 + 2;
        assert_eq!(result, 4);
    }
}


// #[cfg(tests)]
// mod tests {
//     use super::*;
//     use actix_web::tests;
//
//     #[actix_web::tests]
//     async fn user_routes() {
//         std::env::set_var("RUST_LOG", "actix_web=debug");
//         env_logger::init();
//         dotenv::dotenv().ok();
//
//         let connspec = std::env::var("DATABASE_URL").expect("DATABASE_URL");
//         let manager = ConnectionManager::<PgConnection>::new(connspec);
//         let pool = r2d2::Pool::builder()
//             .build(manager)
//             .expect("Failed to create pool.");
//
//         let app = tests::init_service(
//             App::new()
//                 .app_data(web::Data::new(pool.clone()))
//                 .wrap(Logger::default())
//                 .service(get_user)
//         )
//             .await;
//
//         // Insert a user
//         let req = tests::TestRequest::post()
//             .uri("/user")
//             .set_json(&models::NewUser {
//                 name: "Test user".to_owned(),
//             })
//             .to_request();
//
//         let resp: models::User = tests::call_and_read_body_json(&app, req).await;
//
//         assert_eq!(resp.name, "Test user");
//
//         // Get a user
//         let req = tests::TestRequest::get()
//             .uri(&format!("/user/{}", resp.id))
//             .to_request();
//
//         let resp: models::User = tests::call_and_read_body_json(&app, req).await;
//
//         assert_eq!(resp.name, "Test user");
//
//         // Delete new user from table
//         use crate::schema::users::dsl::*;
//         diesel::delete(users.filter(id.eq(resp.id)))
//             .execute(&pool.get().expect("couldn't get db connection from pool"))
//             .expect("couldn't delete tests user from table");
//     }
// }