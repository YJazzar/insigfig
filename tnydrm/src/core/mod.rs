use std::net::TcpListener;

use actix_web::{App, Error, get, HttpResponse, HttpServer, middleware, post, Responder, web};
use actix_web::dev::Server;
use actix_web::middleware::Logger;
use diesel::pg::PgConnection;
use diesel::prelude::*;
use diesel::r2d2::{self, ConnectionManager, Pool};
use diesel_migrations::embed_migrations;
use env_logger::Env;
use tracing::Instrument;
use tracing::subscriber::set_global_default;
use tracing_actix_web::TracingLogger;
use tracing_bunyan_formatter::{BunyanFormattingLayer, JsonStorageLayer};
use tracing_log::LogTracer;
use tracing_subscriber::{EnvFilter, layer::SubscriberExt, Registry};
use uuid::Uuid;
use crate::actions;

pub type DbPool = r2d2::Pool<ConnectionManager<PgConnection>>;


/// Finds user by UID.
#[get("/user/{user_id}")]
pub async fn get_user(
    pool: web::Data<DbPool>,
    user_uid: web::Path<String>,
) -> Result<HttpResponse, Error> {
    let user_uid = user_uid.into_inner();
    let copy = user_uid.clone();
    // use web::block to offload blocking Diesel core without blocking tests-server-impl thread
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


#[get("/health_check")]
pub async fn health_check() -> impl Responder {
    HttpResponse::Ok()
}

#[post("/echo")]
pub async fn echo(req_body: String) -> impl Responder {
    tracing::info!("Inside echo here");
    HttpResponse::Ok().body(req_body)
}
