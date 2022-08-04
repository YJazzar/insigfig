use std::future::{ready, Ready};

use actix_web::{
    dev::{forward_ready, Service, ServiceRequest, ServiceResponse, Transform},
    Error,
};
use futures_util::future::LocalBoxFuture;

pub mod key_manager;
pub mod verifier;

#[derive(Debug)]
pub enum AuthenticationError {
    InvalidKey,
    NoKidFound, 
    InvalidAlgorithmUsed,
    FailedRsaDecode,
    FailedAuthentication,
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
        ready(Ok(AuthenticatorMiddleware { service }))
    }
}

pub struct AuthenticatorMiddleware<S> {
    service: S,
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

        let bearer = req.headers().get("Authorization");
        let jwt = match bearer {
            Some(header_value) => header_value.to_str().unwrap(), 
            None => "No authorization key found",
        }; 
        tracing::info!("Found the JWT: {}", jwt);
        
        let result = verifier::verify(&jwt.to_owned());
        tracing::info!("Authentication result: {:#?}", result);


        let fut = self.service.call(req);

        Box::pin(async move {
            let res = fut.await?;

            println!("Hi from response");
            Ok(res)
        })
    }
}