use std::sync::{Arc, Mutex};
use tokio::time::sleep;

use crate::authentication::key_fetcher;
use crate::authentication::verifier::Verifier;
use crate::authentication::config::JWK_CONFIGURATION;


#[derive(Clone, Copy)]
pub struct BackgroundTask {
    started: bool,
}
impl BackgroundTask {
    pub fn new() -> BackgroundTask {
        return BackgroundTask {
            started: false,
        };
    }

    pub fn start_periodic_key_update(&mut self, verifier: Arc<Mutex<Verifier>>) {
        // If it was started or ended, then don't start it again
        if !self.started {
            return; 
        }

        // Get references to the things we care about
        tracing::info!("Starting periodic refresh");

        // Create the repeating task and start running it
        tokio::spawn(async move {
            
            tracing::info!("Inside periodic refresh");
            loop {
                let fetch_result = key_fetcher::fetch_keys().await;
                let delay = match fetch_result {
                    Ok(jwk_keys) => {
                        {
                            // Lock verifier and set the keys
                            let mut verifier = verifier.lock().unwrap();
                            verifier.set_keys(&jwk_keys.keys);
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
                sleep(delay).await;
            }
        });

        self.started = true; 
    }
}
