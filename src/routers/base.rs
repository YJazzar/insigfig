use actix_web::{
    get, post,
    web::{self},
    Error, HttpResponse,
};

use futures_util::StreamExt;
// use sea_orm::prelude::*;

use crate::utils::{insigerror::InSigError, insigsuccess::InSigSuccess};

pub fn base_router(configurator: &mut web::ServiceConfig) {
    configurator.service(health_check);
    configurator.service(randomPayload);
}

#[get("/health_check")]
async fn health_check() -> Result<HttpResponse, Error> {
    Ok(HttpResponse::Ok().finish())
}

#[post("/randomPayload")]
async fn randomPayload(mut payload: web::Payload) -> Result<InSigSuccess, InSigError> {
    // payload is a stream of Bytes objects
    let mut body = web::BytesMut::new();
    while let Some(chunk) = payload.next().await {
        let chunk = chunk.or_else(|err| {
            Err(InSigError::build("No user found")
                .msg("Try logging out then logging back in")
                .error_obj(err.into()))
        })?;
        // // limit max size of in-memory payload
        // if (body.len() + chunk.len()) > MAX_SIZE {
        //     return Err(error::ErrorBadRequest("overflow"));
        // }
        body.extend_from_slice(&chunk);
    }
    println!("Received data hehe");
    println!("{:#?}", body);

    return Ok(InSigSuccess::new(format!("got this stuffs: {:#?}", body)));
}
