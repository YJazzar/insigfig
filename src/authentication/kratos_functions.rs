use serde_json::json;

use crate::{
    authentication::auth_types::KratosIdentity,
    core::config::get_configuration,
    utils::{insigerror::InSigError, request_helper::RequestHelper},
};

use super::auth_types::KratosAdminMetadata;

//user.identity.id
pub async fn get_user_admin_metadata(user_id: &String) -> Result<KratosAdminMetadata, InSigError> {
    tracing::debug!("Getting admin metadata for the user: {:}", user_id);

    let kratos_url = format!(
        "{:}/admin/identities/{:}",
        get_configuration(false).kratos.admin_address,
        user_id
    );

    // Make the request to kratos and parse the body
    let response = RequestHelper::make_get_request(kratos_url, None)
        .await
        .or_else(|err| {
            Err(InSigError::build("Couldn't send a GET request to Kratos")
                .msg("Check if the service is offline right now")
                .error_obj(Box::new(err)))
        })?;

    let body_text = response.text().await.or_else(|err| {
        Err(
            InSigError::build("Error while reading the response from Kratos")
                .error_obj(Box::new(err)),
        )
    })?;

    // If no user_info was found in the request body (unlikely unless the request itself fails), early quit
    let user_info: KratosIdentity = match serde_json::from_str(&body_text) {
        Ok(user) => user,
        Err(err) => {
            tracing::error!("Could not parse kratos info about the user when retrieving admin metadata. Details: {:#?}", err);

            return Err(InSigError::build(
                "Could not parse kratos info about the user when retrieving admin metadata",
            )
            .error_obj(Box::new(err)));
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

pub async fn update_user_admin_metadata(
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

    let body = json!({
        "schema_id": user_identity.schema_id,
        "state": user_identity.state,
        "traits": user_identity.traits,
        "metadata_admin": new_metadata
    });

    tracing::info!("New metadata payload: {:}", body);

    // Make the request to kratos and parse the body
    let response = RequestHelper::make_post_request(kratos_url, body.to_string())
        .await
        .or_else(|err| {
            Err(InSigError::build("Could not send a POST request to Kratos")
                .msg("Check if the service is offline")
                .error_obj(Box::new(err)))
        })?;
    if response.status().is_success() {
        return Ok(());
    }

    let response_str = format!("{:#?}", response);
    let body = response.text().await;

    return Err(
        InSigError::build("Something went wrong when updating user's admin metadata.").msg(
            format!(
                "Response data from Kratos after updated data was sent: {:} \n Kratos body: {:#?}",
                response_str, body
            ),
        ),
    );
}
