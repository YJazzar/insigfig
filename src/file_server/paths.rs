use super::asset_descriptor::AssetDescriptor;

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
        format!("./users/{}{}", user_id, path_type.get_value())
    }

    pub fn get_asset_path(
        user_id: &String,
        descriptor: &AssetDescriptor,
        file_name: &String,
    ) -> String {
        // Finds the "/photos" folder for the user
        let base_path = PathConstructor::get_user_folder_path(user_id, &PathType::Photos);

        // Appends the folder path and the file name
        format!("{}{}/{}", base_path, descriptor.folder_dir(), file_name)
    }
}
