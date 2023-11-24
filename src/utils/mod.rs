use self::{insigerror::InSigError, insigsuccess::InSigSuccess};

pub mod insigerror;
pub mod insigsuccess;
pub mod misc;
pub mod request_helper;

pub type InSigResponseType<Generic> = Result<InSigSuccess<Generic>, InSigError>;
