use std::{
    ffi::OsStr,
    path::{Path, PathBuf},
};

use super::asset_descriptor::AssetDescriptor;
use crate::core::config;
use crate::utils::insigerror::InSigError;

pub enum PathType {
    Photos,
}
impl PathType {
    pub fn get_value(&self) -> &str {
        match self {
            PathType::Photos => "/photos",
        }
    }
}

pub struct PathConstructor;
impl PathConstructor {
    pub fn get_user_folder_path(user_id: &String, path_type: &PathType) -> String {
        let config = config::get_configuration();
        format!(
            "{}/{}{}",
            config.server_options.user_data_dir,
            user_id,
            path_type.get_value()
        )
    }

    pub fn create_new_asset_path(
        user_id: &String,
        descriptor: &AssetDescriptor,
        file_name: &String,
    ) -> Result<PathBuf, InSigError> {
        // Finds the "/photos" folder for the user
        let base_path = PathConstructor::get_user_folder_path(user_id, &PathType::Photos);

        // Appends the folder path and the file name
        let path_str = format!("{}{}/{}", base_path, descriptor.folder_dir(), file_name);
        let path = Path::new(path_str.as_str());

        tracing::debug!("Checking if a new asset can be created in: {path_str}");

        if !path.exists() {
            tracing::debug!("Confirmed no asset exists at that path");

            // Sanity check. Otherwise we can't store the path accurately in the database
            if path.to_str().is_none() {
                return Err(InSigError::simple(
                    "We somehow created a new path for an asset that contains non UTF8 characters",
                    "Check if the filename sent by the device contains anything weird",
                )
                .error_obj_as_str(format!("Path created: {:#?}", path.to_string_lossy())));
            }

            return Ok(path.to_path_buf());
        }

        tracing::debug!("A path collision was detected. Trying other paths");

        let path_no_ext = path.with_extension("");
        let path_no_ext = path_no_ext.as_os_str();
        let ext = path.extension().map_or(OsStr::new(""), |v| v);
        let mut n = 0;
        loop {
            n = n + 1;
            let mut test_path = path_no_ext.to_owned();
            test_path.push(format!(" ({n})."));
            test_path.push(ext);
            let path = Path::new(&test_path);

            tracing::debug!("Testing path: {:#?}", test_path);

            if !path.exists() {
                tracing::debug!("Confirmed no asset exist here. Using the path: {test_path:#?}");

                // Sanity check. Otherwise we can't store the path accurately in the database
                if path.to_str().is_none() {
                    return Err(InSigError::simple(
                    "We somehow created a new path for an asset that contains non UTF8 characters", 
                    "Check if the filename sent by the device contains anything weird")
                    .error_obj_as_str(format!("Path created: {:#?}", path.to_string_lossy()))
                );
                }
                return Ok(path.to_path_buf());
            }
        }
    }
}
