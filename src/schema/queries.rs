

pub const Q_INSERT_ASSET_RETURNING: &str = 
    "INSERT INTO insigfig.\"TnydrmAsset\" (user_id, server_path, device_path, device_file_name, file_size)
    VALUES ($1, $2, $3, $4, $5)
    RETURNING *;";