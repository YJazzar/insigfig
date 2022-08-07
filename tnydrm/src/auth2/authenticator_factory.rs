use crate::auth2::authenticator_middleware::AuthenticatorMiddleware;
use crate::auth2::verifier::Verifier;
use crate::auth2::config::JWK_CONFIGURATION;
use crate::auth2::key_fetcher;
use crate::auth2::key_fetcher::Jwks;

use tokio::task::JoinHandle;
use tokio::time::sleep;
use std::sync::{Arc, Mutex};
use std::future::{ready, Ready};
use actix_web::{
    dev::{Service, ServiceRequest, ServiceResponse, Transform},
    Error,
};

// There are two steps in middleware processing.
// 1. Middleware initialization, middleware factory gets called with
//    next service in chain as parameter.
// 2. Middleware's call method gets called with normal request.
#[derive(Clone)]
pub struct AuthenticatorFactory {
    verifier: Arc<Mutex<Verifier>>,
    task_handler: Arc<Mutex<Box<JoinHandle<()>>>>,
}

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
            verifier: self.verifier.clone(),
        }));
    }
    
}

impl AuthenticatorFactory {
    pub fn new(jwk_key_result: &Jwks) -> AuthenticatorFactory {
        tracing::error!("JWK AUTH's new() is called");

        // Construct the struct object and return it.
        let mut instance = AuthenticatorFactory {
            verifier: Arc::new(Mutex::new(Verifier::new(&jwk_key_result.keys))),
            task_handler: Arc::new(Mutex::new(Box::new(tokio::spawn(async {})))),
        };
        instance.start_periodic_key_update();
        instance
    }

    
    fn start_periodic_key_update(&mut self) {
        // Get references to the things we care about
        tracing::info!("Starting periodic refresh");
        let verifier_ref = Arc::clone(&self.verifier);

        // Create the repeating task and start running it
        tokio::spawn(async move {
            
            tracing::info!("Inside periodic refresh");
            loop {
                let fetch_result = key_fetcher::fetch_keys().await;
                let delay = match fetch_result {
                    Ok(jwk_keys) => {
                        {
                            // Lock verifier and set the keys
                            let mut verifier = verifier_ref.lock().unwrap();
                            verifier.set_keys(jwk_keys.keys);
                        }
                        tracing::info!(
                            "Updated JWK Keys. Next refresh will be in {:?}",
                            jwk_keys.validity
                        );
                        jwk_keys.validity
                    }
                    Err(_) => {
                        tracing::error!(
                            "Could not update JWK Keys. Retrying in {:?}",
                            JWK_CONFIGURATION.fallback_timeout
                        );
                        JWK_CONFIGURATION.fallback_timeout
                    }
                };
                sleep(JWK_CONFIGURATION.fallback_timeout).await;
            }
        });
    }
}

impl Drop for AuthenticatorFactory {
    // Need to make sure the periodic task is ended
    fn drop(&mut self) {
        let handler = self.task_handler.lock().unwrap();
        handler.abort();
    }
}
