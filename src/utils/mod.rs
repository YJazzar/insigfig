use self::{insigerror::InSigError, insigsuccess::InSigSuccess};

pub mod insigerror;
pub mod insigsuccess;
pub mod misc;
pub mod request_helper;
pub mod multipart_parser;

pub type InSigResponseType<Generic> = Result<InSigSuccess<Generic>, InSigError>;
