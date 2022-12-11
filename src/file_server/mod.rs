use std::{
    fs::{self, File},
    io::{BufReader, BufWriter, Read, Write},
};

use actix_web::web::Payload;
use futures_util::StreamExt;

use crate::utils::insigerror::InSigError;

enum PathType {
    photos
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
            Err(InSigError::from_err(Box::new(error)))?
        }

        Ok(())
    }

    // Stores payload data as a file
    pub async fn store_photo(user_id: &String, mut photo_data: Payload, file_name: &String) -> Result<(), InSigError> {
        
        // Write the modified data.
        let path = format!("{}/{}", FileServer::get_path(&user_id, &PathType::photos), file_name);
        let file_handle = File::create(path).or_else(|err| Err(InSigError::from_err(Box::new(err))))?;
        let mut file_writer = BufWriter::new(file_handle);

        while let Some(line) = photo_data.next().await {
            match line {
                Ok(bytes) => {
                    file_writer.write(&bytes)
                    .or_else(|error| Err(InSigError::from_err(Box::new(error))))?;
                }
                Err(error) => Err(InSigError::from_err(Box::new(error)))?,
            }
        }

        Ok(())
    }
}
