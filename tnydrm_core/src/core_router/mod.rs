use actix_web::{get, web, Error, HttpResponse, Responder};
use tnydrm_lib::{authorization::AuthorizationRouter, errors::TnyError, router::ApplicationRouter};
// use tnydrm_lib::authentication::{AuthClaims, AuthHeader};

pub struct CoreRouter();
impl ApplicationRouter for CoreRouter {
    fn configure(configurator: &mut web::ServiceConfig) {
        configurator.service(health_check);
        configurator.configure(AuthorizationRouter::configure);
    }
}

#[shadow_gen(ReqType = "Post", Body = "SomeStruct", response = "okay")]
#[allow(dead_code)]
#[post("/login")]
pub async fn test_fn_login(
    pool: web::Data<DbPoolConnections>,
    user: web::Json<UserLogin>,
    test_param: String,
) -> Result<HttpResponse, TnyError> {
    // First make sure the username and password pair exist
}

#[shadow_gen(Output = "test", GenType = "sdsasdsa")]
#[get("/health_check")]
pub async fn health_check() -> Result<HttpResponse, Error> {
    Err(TnyError::from_msg(format!("No user found with uid: jhgj")))?
    // HttpResponse::Ok()
}
