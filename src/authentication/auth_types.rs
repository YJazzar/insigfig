type DateTime = Option<String>;

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmIV1 {
    pub body: String,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct WhoAmI {
    pub raw_data: Option<String>, // TODO: remove. Don't rely on this
    pub active: bool,
    pub authenticated_at: DateTime,
    pub expires_at: DateTime,
    pub issued_at: DateTime,
    pub id: String,
    pub identity: KratosIdentity,
}
impl WhoAmI {
    pub fn get_id(&self) -> String {
        return self.identity.id.clone();
    }
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosIdentity {
    pub created_at: DateTime,
    pub id: String,
    pub metadata_public: Option<KratosPublicMetadata>,
    pub metadata_admin: Option<KratosAdminMetadata>,
    pub state: Option<String>,
    pub schema_id: Option<String>,
    pub schema_url: Option<String>,
    pub traits: Option<KratosTrait>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosTrait {
    username: Option<String>,
    email: Option<String>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosAdminMetadata {
    pub resources_initialized: Option<bool>,
}

#[derive(Debug, serde::Deserialize, serde::Serialize, Clone)]
pub struct KratosPublicMetadata {}
