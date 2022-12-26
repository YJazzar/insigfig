use std::{
    fs::{self, File},
    io::{BufReader, BufWriter, Read, Write},
};

use actix_web::web::Payload;
use futures_util::StreamExt;

use crate::utils::insigerror::InSigError;

enum PathType {
    photos,
}
impl PathType {
    fn get_value(&self) -> &str {
        match self {
            PathType::photos => "/photos",
        }
    }
}

pub struct FileServer;
impl FileServer {
    fn get_path(user_id: &String, path_type: &PathType) -> String {
        format!("./users/{}{}", user_id, path_type.get_value())
    }

    /// Call this function when a new user is registered to create their own folders
    pub fn create_user_folders(user_id: &String) -> Result<(), InSigError> {
        // Create the user folder and the photos folder all in one go
        let result = fs::create_dir_all(FileServer::get_path(&user_id, &PathType::photos));
        if let Err(error) = result {
            Err(InSigError::build("Failed to create user resources")
                .msg("Try again or debug why")
                .error_obj(error.into()))?
        }

        Ok(())
    }

    /// Stores payload data as a file
    ///
    /// Parameters: \
    /// `user_id: &String` will determine the user folder to save to \
    /// `photo_data: Payload` should be the stream data containing the image file \
    /// `file_name: &String` will be the photo's file name to be stored \
    /// Returns the file path and size of the file stored as a tuple
    pub async fn store_photo(
        user_id: &String,
        mut photo_data: Payload,
        file_name: &String,
    ) -> Result<(String, u64), InSigError> {
        // Write the modified data.
        let path = format!(
            "{}/{}",
            FileServer::get_path(&user_id, &PathType::photos),
            file_name
        );
        let file_handle = File::create(path.to_owned()).or_else(|error| {
            Err(
                InSigError::build("Could not get a file handle when saving new image")
                    .msg("Check for any name conflicts and try again, or debug")
                    .error_obj(error.into()),
            )
        })?;
        let mut file_writer = BufWriter::new(file_handle);

        while let Some(line) = photo_data.next().await {
            match line {
                Ok(bytes) => {
                    file_writer.write(&bytes).or_else(|error| {
                        Err(InSigError::build("Error while saving photo to disk")
                        .error_obj(error.into()))
                    })?;
                }
                Err(error) => Err(
                    InSigError::build("Error while reading file from HTTP packet")
                        .error_obj(error.into()),
                )?,
            }
        }

        // Flush all contents of the file
        file_writer.flush().or_else(|error| {
            Err(
                InSigError::build("Couldn't retrieve file metadata after the photo was saved")
                    .error_obj(error.into()),
            )
        })?;

        let metadata = File::open(path.to_owned())
            .or_else(|error| {
                Err(InSigError::build(format!(
                    "Couldn't find the photo in the file server with the path: {}",
                    path
                ))
                .error_obj(error.into()))
            })?
            .metadata()
            .or_else(|error| {
                Err(
                    InSigError::build("Couldn't retrieve file metadata after the photo was saved")
                        .error_obj(error.into()),
                )
            })?;

        Ok((path, metadata.len()))
    }
}
