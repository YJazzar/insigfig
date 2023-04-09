use actix_web::HttpRequest;
use chrono::{DateTime, Utc};
use serde::Serializer;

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
    let header_value = header_value.to_str().map_err(|err| {
        InSigError::build(format!(
            "Failed to convert the header `{}` to a valid string",
            key.as_ref()
        ))
        .error_obj(err.into())
    })?;

    Ok(header_value)
}

/// Given a time string, get the Date representation for it:
pub mod serialize_iso8601 {
    use chrono::{DateTime, Utc};
    use serde::{self, Deserialize, Deserializer, Serializer};

    pub fn serialize<S>(date: &DateTime<Utc>, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        let s = format!("{}", date.to_rfc3339());
        serializer.serialize_str(&s)
    }

    pub fn deserialize<'de, D>(deserializer: D) -> Result<DateTime<Utc>, D::Error>
    where
        D: Deserializer<'de>,
    {
        let date_string = String::deserialize(deserializer)?;
        let t = DateTime::parse_from_rfc3339(&date_string).map_err(serde::de::Error::custom)?;
        return Ok(t.into());
    }
}

pub mod serialize_iso8601_optional {
    use chrono::{DateTime, Utc};
    use serde::{self, Deserialize, Deserializer, Serializer};

    pub fn serialize<S>(date: &Option<DateTime<Utc>>, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        match date {
            None => serializer.serialize_none(),
            Some(date) => {
                let date_string = format!("{}", date.to_rfc3339());
                serializer.serialize_str(&date_string)
            }
        }
    }

    pub fn deserialize<'de, D>(deserializer: D) -> Result<Option<DateTime<Utc>>, D::Error>
    where
        D: Deserializer<'de>,
    {
        let date_string: Option<String> = Option::deserialize(deserializer)?;
        if let Some(date_string) = date_string {
            let t = DateTime::parse_from_rfc3339(&date_string).map_err(serde::de::Error::custom)?;
            return Ok(Some(t.into()));
        }

        Ok(None)
    }
}
