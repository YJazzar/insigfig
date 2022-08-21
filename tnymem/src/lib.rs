use actix_web::{post, web, Error, HttpResponse};
use tnydrm_lib::router::ApplicationRouter;

pub struct AppRouter();
impl ApplicationRouter for AppRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(user_init);
    }
}

#[post("/tnymem/user_init")]
pub async fn user_init() -> Result<HttpResponse, Error> {
    // tracing::error!("MIN IO response: {:#?}", response);

    // let response = response.map_err(|error| HttpResponse::InternalServerError().body(format!("{:#?}", error)))?;

    // match response {
    //     Ok(data) => ,
    //     Err(error) => TnyError::from_err(error)?
    // }
    Ok(HttpResponse::Ok().body(format!("hi there")))
}
