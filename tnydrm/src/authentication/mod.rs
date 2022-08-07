use std::future::{ready, Ready};
use std::sync::Arc;
use std::sync::Mutex;

use actix_web::{
    dev::{forward_ready, Service, ServiceRequest, ServiceResponse, Transform},
    Error,
};
use futures_util::future::LocalBoxFuture;

use self::key_manager::KeyManager;

pub mod key_manager;
pub mod verifier;

#[derive(Debug)]
pub enum AuthenticationError {
    InvalidKey,
    NoKidFound,
    InvalidAlgorithmUsed,
    FailedRsaDecode,
    FailedAuthentication,
    FailedToFetchRsaKeys,
}

// There are two steps in middleware processing.
// 1. Middleware initialization, middleware factory gets called with
//    next service in chain as parameter.
// 2. Middleware's call method gets called with normal request.
pub struct Authenticator;

// Middleware factory is `Transform` trait
// `S` - type of the next service
// `B` - type of response's body
impl<S, B> Transform<S, ServiceRequest> for Authenticator
where
    S: Service<ServiceRequest, Response = ServiceResponse<B>, Error = Error>,
    S::Future: 'static,
    B: 'static,
{
    type Response = ServiceResponse<B>;
    type Error = Error;
    type InitError = ();
    type Transform = AuthenticatorMiddleware<S>;
    type Future = Ready<Result<Self::Transform, Self::InitError>>;

    fn new_transform(&self, service: S) -> Self::Future {
        ready(Ok(AuthenticatorMiddleware {
            service,
            key_manager: Arc::new(KeyManager::new()),
        }))
    }
}

pub struct AuthenticatorMiddleware<S> {
    service: S,
    key_manager: Arc<KeyManager>,
}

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

        // get the JWT
        let bearer = &req.headers().get("Authorization").clone();
        let jwt = match bearer {
            Some(header_value) => header_value.to_str().unwrap().clone(),
            None => "No authorization key found",
        }
        .to_owned();

        let fut = self.service.call(req);

        Box::pin(async move {
            tracing::info!("Found the JWT: {}", jwt);

            let result = verifier::verify(*self.key_manager, &jwt);
            tracing::info!("Authentication result: {:#?}", result.await);

            let res = fut.await?;

            println!("Hi from response");
            Ok(res)
        })
    }
}
