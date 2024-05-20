#[derive(Default, Debug, Clone, PartialEq)]
pub enum AssetDescriptor {
    #[default]
    Unknown,
    RecipeAsset,
    PhotosAsset,
}
impl AssetDescriptor {
    /// Returns the folder name for this asset descriptor
    pub fn folder_dir(&self) -> &str {
        match self {
            AssetDescriptor::RecipeAsset => "/recipe_assets",
            AssetDescriptor::PhotosAsset => "/photos_assets",
            AssetDescriptor::Unknown => "/unknown",
        }
    }

    /// Maps the rust enum to a string the client/database expects
    pub fn to_client(&self) -> &str {
        match self {
            AssetDescriptor::RecipeAsset => "recipeAsset",
            AssetDescriptor::PhotosAsset => "photosAsset",
            _ => "/unknown",
        }
    }

    /// Maps the client/database string to a rust enum
    pub fn from_client(value: &str) -> Self {
        match value {
            "recipeAsset" => AssetDescriptor::RecipeAsset,
            "photosAsset" => AssetDescriptor::PhotosAsset,
            _ => AssetDescriptor::Unknown,
        }
    }
}

// Handles serializing from the rust enum to the client type
impl serde::Serialize for AssetDescriptor {
    fn serialize<S>(&self, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: serde::Serializer,
    {
        serializer.serialize_str(self.to_client())
    }
}

// Handles serializing from the client type to the rust enum
impl<'de> serde::Deserialize<'de> for AssetDescriptor {
    fn deserialize<D>(deserializer: D) -> Result<Self, D::Error>
    where
        D: serde::Deserializer<'de>,
    {
        deserializer.deserialize_str(AssetDescriptorVisitor)
    }
}

// Actual implementation for the deserialize function
struct AssetDescriptorVisitor;
impl<'de> serde::de::Visitor<'de> for AssetDescriptorVisitor {
    type Value = AssetDescriptor;

    fn expecting(&self, formatter: &mut std::fmt::Formatter) -> std::fmt::Result {
        formatter.write_str(
            "a string that can be mapped to one of the client values for AssetDescriptor",
        )
    }

    fn visit_str<E>(self, v: &str) -> Result<Self::Value, E>
    where
        E: serde::de::Error,
    {
        Ok(AssetDescriptor::from_client(v))
    }
}
