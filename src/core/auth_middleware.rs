// use std::{future::{ready, Ready}};

// use actix_web::{
//     dev::{forward_ready, Service, ServiceRequest, ServiceResponse, Transform},
//     Error, HttpMessage,
// };
// use futures_util::future::LocalBoxFuture;

// // There are two steps in middleware processing.
// // 1. Middleware initialization, middleware factory gets called with
// //    next service in chain as parameter.
// // 2. Middleware's call method gets called with normal request.
// pub struct AuthenticationTransform;

// // Middleware factory is `Transform` trait
// // `S` - type of the next service
// // `B` - type of response's body
// impl<S, B> Transform<S, ServiceRequest> for AuthenticationTransform
// where
//     S: Service<ServiceRequest, Response = ServiceResponse<B>, Error = Error>,
//     S::Future: 'static,
//     B: 'static,
// {
//     type Response = ServiceResponse<B>;
//     type Error = Error;
//     type InitError = ();
//     type Transform = AuthMiddleware<S>;
//     type Future = Ready<Result<Self::Transform, Self::InitError>>;

//     fn new_transform(&self, service: S) -> Self::Future {
//         ready(Ok(AuthMiddleware { service }))
//     }
// }

// pub struct AuthMiddleware<S> {
//     service: S,
// }

// impl<S, B> Service<ServiceRequest> for AuthMiddleware<S>
// where
//     S: Service<ServiceRequest, Response = ServiceResponse<B>, Error = Error>,
//     S::Future: 'static,
//     B: 'static,
// {
//     type Response = ServiceResponse<B>;
//     type Error = Error;
//     type Future = LocalBoxFuture<'static, Result<Self::Response, Self::Error>>;

//     forward_ready!(service);

//     fn call(&self, req: ServiceRequest) -> Self::Future {
//         println!("Hi from start. You requested: {}", req.path());

//         // Act
//         let fut = self.service.call(req);

//         Box::pin(async move {
//             // let response = client
//             //     // Use the returned application address
//             //     .get(&format!("http://localhost:4433/sessions/whoami"))
//             //     .send()
//             //     .await
//             //     .expect("Failed to execute request.");

//             // req.extensions_mut()
//             //     .insert::<UserWhoAmI>(UserWhoAmI { response: response.text() });
//             // req.extensions_mut()
//             //     .insert::<Result<jsonwebtoken::Header, AuthenticationError>>(Ok(ar.header));

//             let res = fut.await?;

//             println!("Hi from response");
//             Ok(res)
//         })
//     }
// }
