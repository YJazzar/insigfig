use futures_util::StreamExt;

use crate::utils::insigerror::InSigError;

pub struct MultipartParsedField {
    pub bytes: Vec<u8>,
    pub name: String,
}

pub struct MultipartParser {}
impl MultipartParser {
    pub async fn parse_packet(
        mut payload: actix_multipart::Multipart,
    ) -> Result<Vec<MultipartParsedField>, InSigError> {
        let mut things: Vec<MultipartParsedField> = Vec::new();

        // iterate over multipart stream
        while let Some(item) = payload.next().await {
            let mut field = item.map_err(|err| {
                return InSigError::build("Something went wrong while parsing a multipart field")
                    .msg(format!("{err:#?}"));
            })?;

            let mut new_thing = MultipartParsedField {
                bytes: Vec::new(),
                name: field.name().to_owned(),
            };

            tracing::debug!("-- FIELD: {field:#?}");

            // Field in turn is stream of *Bytes* object
            while let Some(chunk) = field.next().await {
                let chunk = chunk.map_err(|err| {
                    return InSigError::build(
                        "Something went wrong while parsing a multipart chunk",
                    )
                    .error_obj_as_str(format!("{err:#?}"));
                })?;

                new_thing.bytes.extend_from_slice(chunk.as_ref());
                tracing::debug!("-- CHUNK len: {:?}", chunk.len());
            }

            things.push(new_thing);
        }
        return Ok(things);
    }
}
