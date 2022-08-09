use actix_web::{get, post, HttpResponse, Responder};

use tnydrm_lib::authentication::{AuthClaims, AuthHeader};



#[get("/health_check")]
pub async fn health_check() -> impl Responder {
    HttpResponse::Ok()
}

#[post("/echo")]
pub async fn echo(claims: AuthClaims, header: AuthHeader, req_body: String) -> impl Responder {
    tracing::info!("Inside echo here");
    HttpResponse::Ok().body(format!("{:#?} \n ------ \n {:#?} \n -----\n{:#?}", claims, header, req_body))
}
