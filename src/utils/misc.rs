use actix_web::HttpRequest;

use super::insigerror::InSigError;

/// Given a request object, lookup a packet header and parse it as a string. \
/// - `req` The request object
/// - `key` The key used to lookup the header from `req`
pub fn get_packet_header<AnyString: AsRef<str>>(
    req: &HttpRequest,
    key: AnyString,
) -> Result<&str, InSigError> {
    // Get the image name (ex: "IMG_7156.HEIC")
    let header_value = req.headers().get(key.as_ref()).ok_or_else(|| {
        InSigError::build(format!("Missing the header `{}` in request", key.as_ref()))
    })?;

    // Parse it to a string
    let header_value = header_value.to_str().or_else(|err| {
        Err(InSigError::build(format!(
            "Failed to convert the header `{}` to a valid string",
            key.as_ref()
        ))
        .error_obj(err.into()))
    })?;

    return Ok(header_value);
}
