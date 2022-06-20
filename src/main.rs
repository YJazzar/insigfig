#[macro_use]
extern crate diesel;
#[macro_use]
extern crate diesel_migrations;

use std::net::TcpListener;
use actix_web::{get, middleware, post, web, App, Error, HttpResponse, HttpServer};
use actix_web::dev::Server;
use diesel::prelude::*;
use diesel::r2d2::{self, ConnectionManager, Pool};
use uuid::Uuid;
use diesel::pg::PgConnection;
use actix_web::middleware::Logger;
use diesel_migrations::embed_migrations;
use crate::configuration::get_configuration;
use tracing::Instrument;

mod actions;
mod models;
mod schema;
mod configuration;

type DbPool = r2d2::Pool<ConnectionManager<PgConnection>>;

/// Finds user by UID.
#[get("/user/{user_id}")]
async fn get_user(
    pool: web::Data<DbPool>,
    user_uid: web::Path<String>,
) -> Result<HttpResponse, Error> {
    let user_uid = user_uid.into_inner();
    let copy = user_uid.clone();
    // use web::block to offload blocking Diesel code without blocking server thread
    let user = web::block(move || {
        let conn = pool.get()?;
        actions::find_user_by_uid(user_uid.clone(), &conn)
    })
        .await?
        .map_err(actix_web::error::ErrorInternalServerError)?;

    if let Some(user) = user {
        Ok(HttpResponse::Ok().json(user))
    } else {
        let res = HttpResponse::NotFound().body(format!("No user found with uid: {copy}"));
        Ok(res)
    }
}

embed_migrations!();

#[actix_web::main]
async fn main() -> std::io::Result<()> {
    env_logger::init_from_env(env_logger::Env::new().default_filter_or("info"));

    let config_settings = get_configuration().expect("Could not parse the configuration information");

    tracing::info!("Configuration read in: {:#?}", config_settings);
    tracing::info!("Database URL: {:#?}", config_settings.database.connection_string());

    let manager = ConnectionManager::<PgConnection>::new(config_settings.database.connection_string());

    // https://github.com/diesel-rs/diesel/discussions/2947 to track why max_size is small
    let pool = r2d2::Pool::builder()
        .max_size(1)
        .build(manager)
        .expect("Failed to create pool.");

    tracing::info!("Created database connection pool");
    {
        tracing::info!("Running database migrations");
        embedded_migrations::run_with_output(&pool.get().unwrap(), &mut std::io::stdout());
    }

    tracing::info!("starting HTTP server at http://localhost:{}", config_settings.application_port);

    let address = format!("127.0.0.1:{}", config_settings.application_port);
    let listener = TcpListener::bind(address)?;

   run(listener, pool)?.await
}

pub fn run(
    listener: TcpListener,
    pool: DbPool
) -> Result<Server, std::io::Error> {
    // Capture `connection` from the surrounding environment
    let server = HttpServer::new(move || {
        App::new()
            // set up DB pool to be used with web::Data<Pool> extractor
            .app_data(web::Data::new(pool.clone()))
            .wrap(middleware::Logger::default())
            .service(get_user)
    })
        .listen(listener)?
        .run();

   Ok(server)
}

#[cfg(test)]
mod tests {
    use super::*;
    use actix_web::test;

    #[actix_web::test]
    async fn user_routes() {
        std::env::set_var("RUST_LOG", "actix_web=debug");
        env_logger::init();
        dotenv::dotenv().ok();

        let connspec = std::env::var("DATABASE_URL").expect("DATABASE_URL");
        let manager = ConnectionManager::<PgConnection>::new(connspec);
        let pool = r2d2::Pool::builder()
            .build(manager)
            .expect("Failed to create pool.");

        let app = test::init_service(
            App::new()
                .app_data(web::Data::new(pool.clone()))
                .wrap(Logger::default())
                .service(get_user)
        )
            .await;

        // Insert a user
        let req = test::TestRequest::post()
            .uri("/user")
            .set_json(&models::NewUser {
                name: "Test user".to_owned(),
            })
            .to_request();

        let resp: models::User = test::call_and_read_body_json(&app, req).await;

        assert_eq!(resp.name, "Test user");

        // Get a user
        let req = test::TestRequest::get()
            .uri(&format!("/user/{}", resp.id))
            .to_request();

        let resp: models::User = test::call_and_read_body_json(&app, req).await;

        assert_eq!(resp.name, "Test user");

        // Delete new user from table
        use crate::schema::users::dsl::*;
        diesel::delete(users.filter(id.eq(resp.id)))
            .execute(&pool.get().expect("couldn't get db connection from pool"))
            .expect("couldn't delete test user from table");
    }
}