use crate::authentication::{verifier::Verifier, Claims};

use jsonwebtoken::TokenData;
use std::sync::{Arc, Mutex};

use futures_util::future::LocalBoxFuture;

use actix_web::{
    dev::{forward_ready, Service, ServiceRequest, ServiceResponse},
    Error, HttpMessage,
};

use super::AuthenticationError;

pub struct AuthenticatorMiddleware<S> {
    pub service: S,
    pub verifier: Arc<Mutex<Verifier>>,
}

// Middleware implementation
impl<S, B> Service<ServiceRequest> for AuthenticatorMiddleware<S>
where
    S: Service<ServiceRequest, Response = ServiceResponse<B>, Error = Error>,
    S::Future: 'static,
    B: 'static,
{
    type Response = ServiceResponse<B>;
    type Error = Error;
    type Future = LocalBoxFuture<'static, Result<Self::Response, Self::Error>>;

    forward_ready!(service);

    fn call(&self, req: ServiceRequest) -> Self::Future {
        tracing::info!("Authenticating for the path: {}", req.path());

        let auth_result = self.verify(&req);
        tracing::info!("Authentication result: {:?}", auth_result);

        // Add them so extractors can find them
        match auth_result {
            Ok(ar) => {
                req.extensions_mut()
                    .insert::<Result<Claims, AuthenticationError>>(Ok(ar.claims));
                req.extensions_mut()
                    .insert::<Result<jsonwebtoken::Header, AuthenticationError>>(Ok(ar.header));
            }
            Err(error) => {
                req.extensions_mut().insert::<Result<Claims, AuthenticationError>>(Err(error));
                req.extensions_mut()
                    .insert::<Result<jsonwebtoken::Header, AuthenticationError>>(Err(error));
            }
        };

        let fut = self.service.call(req);
        Box::pin(async move {
            let res = fut.await?;
            Ok(res)
        })
    }
}

impl<S> AuthenticatorMiddleware<S> {
    pub fn verify(&self, req: &ServiceRequest) -> Result<TokenData<Claims>, AuthenticationError> {
        // get the JWT
        let bearer = match &req.headers().get("Authorization").clone() {
            Some(header_value) => header_value.to_str().unwrap(),
            None => "No authorization key found",
        };

        let jwt = get_token_from_header(bearer).ok_or(AuthenticationError::FailedHeaderDecode)?;
        tracing::info!("Found the JWT: {}", jwt);

        let verifier = self.verifier.lock().unwrap();
        verifier.verify(&jwt)
    }
}

fn get_token_from_header(header: &str) -> Option<String> {
    let prefix_len = "Bearer ".len();

    match header.len() {
        l if l < prefix_len => None,
        _ => Some(header[prefix_len..].to_string()),
    }
}
