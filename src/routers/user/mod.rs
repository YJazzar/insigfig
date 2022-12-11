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
    utils::{insigerror::InSigError, insigsuccess::InSigSuccess}, file_server::FileServer,
};

pub fn user_router(configurator: &mut web::ServiceConfig) {
    configurator.service(whoami_test);
    configurator.service(after_registration);
}

#[get("/user/whoami_test")]
async fn whoami_test(req: HttpRequest) -> Result<HttpResponse, Error> {
    let user = authenticator::get_user(req).await;

    if let Some(body) = user {
        let hmm = serde_json::to_value(&body);
        if let Ok(val) = hmm {
            return Ok(HttpResponse::Ok().body(val.to_string()));
        }
    }

    Ok(HttpResponse::Ok().body("{'result': 'no user found'}"))
}

#[post("/user/after_registration")]
async fn after_registration(
    req: HttpRequest,
    blob: Data<BlobServer>,
) -> Result<InSigSuccess, InSigError> {
    tracing::info!("New user registration was reported. Checking if any resources should be initialized for them");

    let user_session = match authenticator::get_user(req).await {
        Some(user_found) => user_found,
        None => Err(InSigError::from_str(
            "The request did not have a valid user session attached",
        ))?,
    };
    let user_id = user_session.identity.id.clone();

    let mut admin_metadata = get_user_admin_metadata(&user_id).await?;

    // Return early if resources have already been initialized for the user
    if let Some(resources_status) = admin_metadata.resources_initialized {
        if resources_status {
            return Ok(InSigSuccess::new(
                "User already has their resources initialized".to_string(),
            ));
        }
    }

    // Create the minio bucket for the user
    let bucket_location = blob.create_user_buckets(&user_id).await?;
    let _ = FileServer::create_user_folders(&user_id)?;

    // Update resource flag and send to kratos
    admin_metadata.resources_initialized = Some(true);
    update_user_admin_metadata(&user_session.identity, admin_metadata).await?;

    return Ok(InSigSuccess::new(format!(
        "New user bucket created: {}",
        bucket_location
    )));
}
