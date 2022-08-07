use crate::authentication::authenticator_middleware::AuthenticatorMiddleware;
use crate::authentication::verifier::Verifier;
use crate::authentication::key_fetcher::Jwks;
use crate::authentication::periodic_task_handler::BackgroundTask;

use std::sync::{Arc, Mutex};
use std::future::{ready, Ready};
use actix_web::{
    dev::{Service, ServiceRequest, ServiceResponse, Transform},
    Error,
};

lazy_static! {
    static ref VERIFIER: Arc<Mutex<Verifier>> = Arc::new(Mutex::new(Verifier::new()));
    static ref BACKGROUND_TASK: Arc<Mutex<BackgroundTask>> = Arc::new(Mutex::new(BackgroundTask::new()));
}


// There are two steps in middleware processing.
// 1. Middleware initialization, middleware factory gets called with
//    next service in chain as parameter.
// 2. Middleware's call method gets called with normal request.
#[derive(Clone, Copy)]
pub struct AuthenticatorFactory();

// Middleware factory is `Transform` trait
// `S` - type of the next service
// `B` - type of response's body
impl<S, B> Transform<S, ServiceRequest> for AuthenticatorFactory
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
        return ready(Ok(AuthenticatorMiddleware {
            service, 
            verifier: VERIFIER.clone(),
        }));
    }
    
}

impl AuthenticatorFactory {
    pub fn new(jwk_key_result: &Jwks) -> AuthenticatorFactory {
        tracing::info!("Creating a new instance of AuthenticatorFactory");

        VERIFIER.lock().unwrap().set_keys(&jwk_key_result.keys);

        // Start the background task if needed.
        let mut bg_task = BACKGROUND_TASK.lock().unwrap(); 
        bg_task.start_periodic_key_update(VERIFIER.clone());

        return AuthenticatorFactory();
    }
}
