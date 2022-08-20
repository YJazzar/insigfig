use std::fs::DirEntry;

pub enum ShadowType {
    Enum(ShadowEnum),
    Fn(ShadowFn),
    Struct(ShadowStruct),
}

pub struct ShadowEnum {
    pub members: Vec<String>,
}

pub struct ShadowFn {
    // pub parameters: Vec<Variable>,
    pub is_public: bool,
    pub is_static: bool,
}

pub struct ShadowStruct {
    // pub members: Vec<Variable>,
}

pub struct ShadowOptions {}

pub struct ShadowItem {
    pub rust_path: DirEntry,           // The path of the file this ShadowItem was extracted from
    pub name: String,                  // All items should have a name
    pub shadow_options: ShadowOptions, // The options passed to the shadow_gen macro
    pub inner_item: ShadowType,        // The "shadow-ed" representation of the item
}
