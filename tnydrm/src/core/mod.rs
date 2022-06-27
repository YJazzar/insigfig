use actix_web::{ Error, get, HttpResponse, post, Responder, web};
use crate::actions;
use crate::startup::DbPoolConnections;


/// Finds user by UID.
#[get("/user/{user_id}")]
pub async fn get_user(
    pool: web::Data<DbPoolConnections>,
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
