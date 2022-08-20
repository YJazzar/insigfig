use std::fmt::format;

use actix_web::{get, post, web, Error, HttpResponse, Responder};
use aws_sdk_s3::Client;
use tnydrm_lib::{errors::TnyError, router::ApplicationRouter};

pub struct AppRouter();
impl ApplicationRouter for AppRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(custom).service(create_bucket);
    }
}

#[get("/custom")]
pub async fn custom() -> impl Responder {
    HttpResponse::Ok().body("this is from a custom endpoint")
}

#[post("/create_bucket/{bucket_name}")]
pub async fn create_bucket(s3: web::Data<Client>, name: web::Path<String>) -> Result<HttpResponse, Error> {
    let response = s3.create_bucket().bucket(name.into_inner()).send().await;
    // tracing::error!("MIN IO response: {:#?}", response);

    // let response = response.map_err(|error| HttpResponse::InternalServerError().body(format!("{:#?}", error)))?;

    // match response {
    //     Ok(data) => ,
    //     Err(error) => TnyError::from_err(error)?
    // }
    Ok(HttpResponse::Ok().body(format!("{:#?}", response)))
}
