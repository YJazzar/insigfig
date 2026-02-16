use self::{insigerror::InSigError, insigsuccess::InSigSuccess};

pub mod db_utils;
pub mod insigerror;
pub mod insigsuccess;
pub mod misc;
pub mod multipart_parser;
pub mod request_helper;

pub type InSigResponseType<Generic> = Result<InSigSuccess<Generic>, InSigError>;
