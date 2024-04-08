use std::{
    fs::{self, File},
    io::{BufWriter, Write},
    path::{Path, PathBuf},
};
use std::io::{BufReader, Read};

use crate::{
    routers::sync_hub::{client_types::AssetDelta, sync_types::SyncRecordParams},
    utils::insigerror::InSigError,
};

mod paths;
use paths::*;

pub mod asset_descriptor;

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

    /// Fetches an asset stored in the server_path and returns the file in bytes
    pub async fn read_asset(server_path: &Path) -> Result<Vec<u8>, InSigError> {
        let f = File::open(server_path).map_err(|error| {
            InSigError::build("Could not get a file handle when reading an existing asset")
                .msg(format!("Check for any name conflicts and try again, or debug. File path tried to read from: {:#?}", server_path))
                .error_obj(error.into())
        })?;
        let mut reader = BufReader::new(f);
        let mut buffer = Vec::new();

        // Read file into vector.
        reader.read_to_end(&mut buffer).map_err(|error| {
            InSigError::build("Could not read the a file and load it into memory")
                .msg(format!("Check for any name conflicts and try again, or debug. File path tried to read from: {:#?}", server_path))
                .error_obj(error.into())
        })?;

        return Ok(buffer);
    }

    /// Stores payload data as a file
    ///
    /// Parameters: \
    /// `server_path: &Path` will determine where to save the data to \
    /// `photo_data: &[u8]` should be the bytes data containing the image file \
    /// Returns the size of the file stored to disk
    pub async fn store_photo<'a>(server_path: &Path, photo_data: &[u8]) -> Result<u64, InSigError> {
        // Write the modified data.
        tracing::debug!("Saving new file to path: {server_path:#?}");

        FileServer::create_dir(&server_path)?;

        let file_handle = File::create(&server_path).map_err(|error| {
            InSigError::build("Could not get a file handle when saving new asset")
                .msg("Check for any name conflicts and try again, or debug")
                .error_obj(error.into())
        })?;

        let mut file_writer = BufWriter::new(file_handle);
        file_writer.write(photo_data).map_err(|error| {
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
                    "Couldn't find the photo in the file server with the path: {:#?}",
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
        Ok(metadata.len())
    }

    pub fn delete_backup_asset(backup_path: &Path) -> Result<(), InSigError> {
        if !backup_path.exists() {
            return Err(InSigError::build("Tried to delete an asset we thought was backed up, but the backup path does not exist.")
           .msg(format!(
               "The path we tried to delete: {backup_path:#?}"
           )));
        }

        tracing::debug!("An asset backup does actually exists. Clearing out old file.");
        std::fs::remove_file(backup_path).map_err(|error| {
            InSigError::build("Couldn't delete an old asset")
                .msg(format!("The path we tried to delete: {backup_path:#?}"))
                .error_obj(error.into())
        })?;

        Ok(())
    }

    pub fn reinstate_backup_asset<'a>(
        backup_path: &Path,
        original_path: &Path,
    ) -> Result<(), InSigError> {
        if !backup_path.exists() {
            return Err(InSigError::build(
                "Tried to reinstate an asset's backup, but could not find the backup asset.",
            )
            .error_obj_as_str(format!(
                "Original asset path: {original_path:#?}. Backup path used: {backup_path:#?}"
            )));
        }

        tracing::debug!(
            "A backup asset was found. Replacing the original asset path: {original_path:#?} with the backup asset path used: {backup_path:#?}"
        );

        std::fs::rename(backup_path, original_path).map_err(|error| {
            InSigError::build("Couldn't reinstate a backup for an asset")
                .msg(format!(
                    "Backup path used: {backup_path:#?}, moving backup to the path: {original_path:#?}"
                ))
                .error_obj(error.into())
        })?;

        Ok(())
    }

    pub fn move_asset_to_backup<'a>(original_path: &PathBuf) -> Result<PathBuf, InSigError> {
        if !original_path.exists() {
            return Err(InSigError::simple(
                "Could not find the existing asset when trying to make a backup for it.",
                "Maybe it got deleted by another in-flight request",
            )
            .error_obj_as_str(format!(
                "Original asset path that we expected to have data in: {original_path:#?}"
            )));
        }

        let mut backup_path_str = original_path.as_os_str().to_owned();
        backup_path_str.push(".backup");
        let backup_path: &Path = Path::new(backup_path_str.as_os_str());

        tracing::debug!(
            "An asset already exists. Clearing out old file to replace with the new one"
        );

        if backup_path.exists() {
            return Err(InSigError::simple(
                "Could not create a backup for the asset.",
                "Maybe there's already another in-flight request to update this asset?",
            )
            .error_obj_as_str(format!(
                "Original asset path: {original_path:#?}. Backup path used: {backup_path_str:#?}"
            )));
        }
        tracing::debug!(
            "Original asset path: {original_path:#?}. Backup path used: {backup_path_str:#?}"
        );

        std::fs::rename(original_path, backup_path).map_err(|error| {
            InSigError::build("Couldn't create a backup for an old asset")
                .msg(format!(
                    "Original asset path: {original_path:#?}. Backup path used: {backup_path_str:#?}"
                ))
                .error_obj(error.into())
        })?;

        Ok(backup_path.to_path_buf())
    }

    fn create_dir(path: &Path) -> Result<(), InSigError> {
        let parent_dir = path.parent().ok_or_else(|| {
            InSigError::build("Couldn't get the parent folder path for the file: {str_path}")
                .msg("It's possible the path was constructed incorrectly or was malformed")
        })?;

        // This can fail if the path already exists
        _ = std::fs::create_dir_all(parent_dir);

        tracing::debug!("Created folder at: {parent_dir:#?}");
        
        Ok(())
    }

    /// Looks up the file path for a given asset if it exits. If it does not exist and the `create_new` param is
    /// true, then we'll allocate a new file path to be stored on the server
    /// Returns a tuple: (bool, PathBuf)
    /// - The bool will be true if the path returned is for an asset that already exists. False if we allocated a new path
    /// - The PathBuf is the actual path returned.
    pub async fn get_path_for_asset<'a>(
        params: &mut SyncRecordParams<'_>,
        asset_delta: &AssetDelta,
        create_new: bool
    ) -> Result<(bool, PathBuf), InSigError> {
        // If the asset already has a server token, then we likely have an older version of the asset
        // So we'll try to return the path for the existing asset
        if let Some(server_token_id) = asset_delta.sync_token.id.token_id {
            let existing_path = sqlx::query!(
                "SELECT insigfig.\"AssetRecord\".* 
                FROM insigfig.\"AssetRecord\"
                INNER JOIN insigfig.\"SyncToken\" ON insigfig.\"AssetRecord\".sync_token_id = insigfig.\"SyncToken\".id 
                WHERE insigfig.\"SyncToken\".token_id = $1 AND insigfig.\"SyncToken\".user_id = $2;",
                server_token_id,
                params.user_id,
            )
            .fetch_one(params.db.as_mut())
            .await
            .map_err(
                InSigError::map_db_err(
                    "Failed to retrieve an asset record from it's token_id.", 
            Some(format!("token_id=[{}] user_id=[{}]", server_token_id, params.user_id).as_str())
                )
            )?;

            let found_path = Path::new(existing_path.server_file_path.as_str());
            if found_path.exists() {
                return Ok((true, found_path.to_path_buf()));
            }

            return Err(InSigError::simple(
                    "We loaded an AssetRecord and found a server file path, but there is not file that exists in the path we found.",
                    format!("The path we were expecting something to be found: {}", &existing_path.server_file_path)));
        }

        if !create_new {
            return Err(InSigError::simple(
                "get_path_for_asset() was called on an asset that doesn't exist on the server yet.",
                "Check that the called passing in false for create_new is only calling it in a place where we the asset should already be created"));
        }

        // If there is no server token in the AssetDelta, then assume the user is trying to create a new asset
        // So we'll request for a new path that shouldn't collide with any other files
        let new_path = PathConstructor::create_new_asset_path(
            &params.user_id,
            &asset_delta.asset_descriptor,
            &asset_delta.file_name.to_owned(),
        )?;

        return Ok((false, new_path));
    }
}
