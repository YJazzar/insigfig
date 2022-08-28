use std::{collections::HashMap, fs::DirEntry, path::PathBuf};

pub struct ShadowEnum {
    pub members: Vec<String>,
}

pub struct ShadowFn {
    // pub parameters: Vec<Variable>,
}

pub struct ShadowStruct {
    // pub members: Vec<Variable>,
}

pub struct ShadowItem {
    pub rust_path: PathBuf,            // The path of the file this ShadowItem was extracted from
    pub name: String,                  // All items should have a name
    pub shadow_options: ShadowGenAttr, // The options passed to the shadow_gen macro
    pub inner_item: ShadowType,        // The "shadow-ed" representation of the item
}

// Helper types:

#[derive(Debug)]
pub struct ShadowGenAttr {
    pub output_file: Option<String>,
    // Stores the raw input found while parsing the macro
    pub raw_params: HashMap<String, String>,
}
#[derive(Debug)]
pub enum ShadowType {
    ENDPOINT(EndPoint),
    INTERFACE(Interface),
}
#[derive(Debug)]
pub struct Interface {}

#[derive(Debug, Clone)]
pub struct EndPoint {
    pub req_type: RequestType,
    pub body: Option<String>,
    pub response: Option<String>,
}

#[derive(Debug, PartialEq, Clone)]
pub enum RequestType {
    Post,
    Get,
}
