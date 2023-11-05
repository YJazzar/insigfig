use actix_web::{
    get, post,
    web::{self, Data},
    Error, HttpRequest, HttpResponse,
};

use crate::{
    authentication::{
        authenticator,
        kratos_functions::{get_user_admin_metadata, update_user_admin_metadata},
    },
    blob_server::BlobServer,
    core::config::ApplicationConfig,
    file_server::FileServer,
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess},
};

pub fn user_router(configurator: &mut web::ServiceConfig) {
    configurator.service(whoami_test);
    configurator.service(after_registration);
}

#[get("/user/whoami_test")]
async fn whoami_test(
    req: HttpRequest,
    config: Data<ApplicationConfig>,
) -> Result<HttpResponse, Error> {
    let user = authenticator::get_user(&req, config).await?;

    let parsed_body = serde_json::to_value(user).map_err(|err| {
        InSigError::build("Could not parse Kratos' WhoAmI body.")
            .msg("Something must've gone pretty wrong lol")
            .error_obj(err.into())
    })?;

    Ok(HttpResponse::Ok().body(parsed_body.to_string()))
}

#[post("/user/after_registration")]
async fn after_registration(
    req: HttpRequest,
    _blob: Data<BlobServer>,
    config: Data<ApplicationConfig>,
) -> Result<InSigSuccess<String>, Box<InSigError>> {
    tracing::info!("New user registration was reported. Checking if any resources should be initialized for them");

    let user_session = authenticator::get_user(&req, config.clone()).await?;
    let user_id = user_session.identity.id.clone();

    let mut admin_metadata = get_user_admin_metadata(&user_id, config.clone()).await?;

    // Return early if resources have already been initialized for the user
    if let Some(resources_status) = admin_metadata.resources_initialized {
        if resources_status {
            return Ok(InSigSuccess::new(
                "User already has their resources initialized".to_string(),
            ));
        }
    }

    // Create the minio bucket for the user
    // let bucket_location = blob.create_user_buckets(&user_id).await?;
    let bucket_location = "bucketsss";
    FileServer::create_user_folders(&user_id)?;

    // Update resource flag and send to kratos
    admin_metadata.resources_initialized = Some(true);
    update_user_admin_metadata(&user_session.identity, admin_metadata, config).await?;

    return Ok(InSigSuccess::new(format!(
        "New user bucket created: {}",
        bucket_location
    )));
}
