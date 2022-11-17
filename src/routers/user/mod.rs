use actix_web::{
    get, post,
    web::{self, Data},
    Error, HttpRequest, HttpResponse,
};
use aws_sdk_s3::Client;
use serde_json::json;

use crate::core::{
    authentication::{self, KratosAdminMetadata, KratosIdentity},
    config::get_configuration,
    insigerror::InSigError,
    insigsuccess::InSigSuccess,
    request::{make_get_request, make_post_request},
};

pub fn user_router(configurator: &mut web::ServiceConfig) {
    configurator.service(whoami_test);
    configurator.service(after_registration);
}

#[get("/user/whoami_test")]
async fn whoami_test(req: HttpRequest) -> Result<HttpResponse, Error> {
    let user = authentication::get_user(req).await;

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
    blob: Data<Client>,
) -> Result<InSigSuccess, InSigError> {
    tracing::info!("New user registration was reported. Checking if any resources should be initialized for them");

    let user_session = match authentication::get_user(req).await {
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
            Err(InSigError::from_msg(
                "User already has their resources initialized".to_string(),
            ))?;
        }
    }

    // Create the minio bucket for the user
    let result = blob
        .create_bucket()
        .bucket(user_id.clone())
        .send()
        .await
        .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

    let bucket_location = result
        .location()
        .ok_or_else(|| InSigError::from_str("Could not create a user bucket"))?;

    // Update resource flag and send to kratos
    admin_metadata.resources_initialized = Some(true);
    update_user_admin_metadata(&user_session.identity, admin_metadata).await?;

    return Ok(InSigSuccess::new(format!(
        "New user bucket created: {}",
        bucket_location
    )));
}

//user.identity.id
async fn get_user_admin_metadata(user_id: &String) -> Result<KratosAdminMetadata, InSigError> {
    tracing::debug!("Getting admin metadata for the user: {:}", user_id);

    let kratos_url = format!(
        "{:}/admin/identities/{:}",
        get_configuration(false).kratos.admin_address,
        user_id
    );

    // Make the request to kratos and parse the body
    let response = make_get_request(kratos_url, None)
        .await
        .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

    let body_text = response
        .text()
        .await
        .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

    // If no user_info was found in the request body (unlikely unless the request itself fails), early quit
    let user_info: KratosIdentity = match serde_json::from_str(&body_text) {
        Ok(user) => user,
        Err(err) => {
            tracing::error!("Could not parse kratos info about the user when retrieving admin metadata. Details: {:#?}", err);
            return Err(InSigError::from_err(Box::new(err)));
        }
    };

    let metadata = match user_info.metadata_admin {
        Some(data) => Ok(data),
        None => Ok(KratosAdminMetadata {
            resources_initialized: None,
        }),
    };
    return metadata;
}

async fn update_user_admin_metadata(
    user_identity: &KratosIdentity,
    new_metadata: KratosAdminMetadata,
) -> Result<(), InSigError> {
    let user_id = user_identity.id.clone();

    tracing::debug!(
        "Updating admin metadata for the user: {:} to reflect: {:#?}",
        user_id,
        new_metadata
    );

    let kratos_url = format!(
        "{:}/admin/identities/{:}",
        get_configuration(false).kratos.admin_address,
        user_id
    );

    // let metadata_str = serde_json::to_string(&new_metadata)
    //     .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;

    let body = json!({
        "schema_id": user_identity.schema_id,
        "state": user_identity.state, 
        "traits": user_identity.traits,
        "metadata_admin": new_metadata
    });

    tracing::info!("New metadata payload: {:}", body);

    // Make the request to kratos and parse the body
    let response = make_post_request(kratos_url, body.to_string())
        .await
        .or_else(|err| Err(InSigError::from_err(Box::new(err))))?;
    if response.status().is_success() {
        return Ok(());
    }

    let response_str = format!("{:#?}", response);
    let body = response.text().await;

    return Err(InSigError::from_msg(format!(
        "Something went wrong when updating user's admin metadata. response data {:} \n body: {:#?}",
        response_str, body
    )));
}
