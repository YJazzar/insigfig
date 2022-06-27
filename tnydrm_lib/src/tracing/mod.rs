// use actix_web::dev::{ServiceResponse, ServiceRequest};
// use actix_web::Error;
// use tracing_actix_web::{TracingLogger, DefaultRootSpanBuilder, RootSpanBuilder};
// use tracing::Span;
//
// pub struct DomainRootSpanBuilder;
//
// impl RootSpanBuilder for DomainRootSpanBuilder {
//     fn on_request_start(request: &ServiceRequest) -> Span {
//         tracing_actix_web::root_span!(request)
//     }
//
//     fn on_request_end<B>(span: Span, outcome: &Result<ServiceResponse<B>, Error>) {
//         DefaultRootSpanBuilder::on_request_end(span, outcome);
//     }
// }


mod formatting_layer;
mod storage_layer;

pub use formatting_layer::*;
pub use storage_layer::*;