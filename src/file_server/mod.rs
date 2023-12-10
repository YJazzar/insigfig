use std::{
    fs::{self, File},
    io::{BufWriter, Write},
    path::Path,
};

use crate::utils::insigerror::InSigError;

mod paths;
use paths::*;

pub mod asset_descriptor;
use asset_descriptor::*;

pub struct FileServer;
impl FileServer {
    /// Call this function when a new user is registered to create their own folders
    pub fn create_user_folders(user_id: &String) -> Result<(), InSigError> {
        // Create the user folder and the photos folder all in one go
        let result = fs::create_dir_all(PathConstructor::get_user_folder_path(
            user_id,
            &PathType::Photos,
        ));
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
        asset_descriptor: &AssetDescriptor,
        photo_data: &[u8],
        file_name: &str,
    ) -> Result<(String, u64), InSigError> {
        // Write the modified data.
        let server_path =
            PathConstructor::get_asset_path(user_id, asset_descriptor, &file_name.to_owned());
        tracing::debug!("Saving new file to path: {server_path}");

        FileServer::create_dir(&server_path)?;

        let file_handle = File::create(&server_path).map_err(|error| {
            InSigError::build("Could not get a file handle when saving new image")
                .msg("Check for any name conflicts and try again, or debug")
                .error_obj(error.into())
        })?;

        let mut file_writer = BufWriter::new(file_handle);
        file_writer.write(&photo_data).map_err(|error| {
            InSigError::build("Error while saving photo to disk").error_obj(error.into())
        })?;

        // Flush all contents of the file
        file_writer.flush().map_err(|error| {
            InSigError::build("Couldn't retrieve file metadata after the photo was saved")
                .error_obj(error.into())
        })?;

        // Get the metadata of the file (to extract the size)
        let metadata = File::open(&server_path)
            .map_err(|error| {
                InSigError::build(format!(
                    "Couldn't find the photo in the file server with the path: {}",
                    server_path
                ))
                .error_obj(error.into())
            })?
            .metadata()
            .map_err(|error| {
                InSigError::build("Couldn't retrieve file metadata after the photo was saved")
                    .error_obj(error.into())
            })?;

        // Extract file size and return the path and size
        Ok((server_path, metadata.len()))
    }

    pub fn check_asset_exists(
        user_id: &String,
        asset_descriptor: &AssetDescriptor,
        file_name: &String,
    ) -> bool {
        let expected_server_path =
            PathConstructor::get_asset_path(user_id, asset_descriptor, file_name);
        let path_to_test = Path::new(expected_server_path.as_str());
        path_to_test.exists()
    }

    fn create_dir(str_path: &str) -> Result<(), InSigError> {
        let path = std::path::Path::new(str_path);
        let parent_dir = path.parent().ok_or_else(|| {
            InSigError::build("Couldn't get the parent folder path for the file: {str_path}")
                .msg("It's possible the path was constructed incorrectly or was malformed")
        })?;

        // This can fail if the path already exists
        _ = std::fs::create_dir_all(parent_dir);

        Ok(())
    }
}
