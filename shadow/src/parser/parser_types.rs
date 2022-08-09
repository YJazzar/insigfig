use crate::files::direntry_to_string;
use std::fs::DirEntry;
use std::path::PathBuf;

#[derive(Debug)]
pub enum AstNode {
    Use(Use),
    Function(Function),
    Struct(Struct),
    Trait(Trait),
    Impl(Impl),
}

#[derive(Debug)]
pub struct VariableType {
    pub type_name: String, // Note: this is the rust type
}
impl VariableType {
    pub fn new() -> VariableType {
        // WARNING: figure out if it's generic or not at the resolver (we might still be appending to the type)
        VariableType {
            type_name: "".to_owned(),
        }
    }

    // the type_name is gradually appended due to limitations with generics
    pub fn append_expected_type(&mut self, expected_t: String) {
        self.type_name.push_str(&expected_t);
    }
}

#[derive(Debug)]
pub struct Variable {
    pub name: String,                // parameter name
    pub expected_type: VariableType, // The type annotation
    pub requires_import: bool,       // Whether it can be handled by regular ts types or not (number, string, boolean, etc...)
    pub is_public: bool,             // Useless for typescript, but helpful for debugging
}
impl Variable {
    pub fn new(name: String) -> Variable {
        Variable {
            name,
            expected_type: VariableType::new(),
            is_public: false,
            requires_import: false,
        }
    }

    pub fn append_expected_type(&mut self, expected_t: String) {
        self.expected_type.append_expected_type(expected_t);
    }
}

#[derive(Debug)]
pub struct Item {
    pub rust_path: PathBuf,
    pub contents: Vec<AstNode>,
}
impl Item {
    pub fn new(rust_path: DirEntry) -> Item {
        Item {
            rust_path: PathBuf::from(direntry_to_string(&rust_path)),
            contents: Vec::new(),
        }
    }
}

#[allow(dead_code)]
#[derive(Debug)]
pub struct TSItem {
    pub ts_path: PathBuf,
    pub contents: Vec<AstNode>,
    pub imports: Vec<(PathBuf, String)>, // Tuple: [0] is the path, [1] is the thing being imported
    pub exported_types: Vec<String>,
}
impl TSItem {
    pub fn new(rust_path: PathBuf) -> TSItem {
        TSItem {
            ts_path: rust_path,
            contents: Vec::new(),
            imports: Vec::new(),
            exported_types: Vec::new(),
        }
    }
}

// TODO: add return types
#[derive(Debug)]
pub struct Function {
    pub name: String,
    pub parameters: Vec<Variable>,
    pub attributes: Vec<String>,
    pub return_type: Option<VariableType>,
    pub is_public: bool,
    pub is_static: bool,   // Checks if "self" will be the first param
    pub is_abstract: bool, // Checks if there will be no body (ex: inside a pure trait)
}
impl Function {
    pub fn new(is_public: bool) -> Function {
        Function {
            name: "".to_owned(),
            parameters: Vec::new(),
            attributes: Vec::new(),
            return_type: None,
            is_public,
            is_static: true,
            is_abstract: false, // Static until proven otherwise
        }
    }

    pub fn append_return_type(&mut self, expected_t: String) {
        if self.return_type.is_some() {
            self.return_type.as_mut().unwrap().append_expected_type(expected_t);
            return;
        }

        let mut vt = VariableType::new();
        vt.append_expected_type(expected_t);
        self.return_type = Some(vt);
    }
}

#[derive(Debug)]
pub enum PathPiece {
    Single(String),
    Multi(Vec<String>),
}
#[derive(Debug)]
pub struct Use {
    // Import paths for other items we might need
    pub mod_path: Vec<PathPiece>, // Expect an array separating out '::'
}
impl Use {
    pub fn new() -> Use {
        Use { mod_path: Vec::new() }
    }
}

#[derive(Debug)]
pub struct Struct {
    pub name: String,
    pub members: Vec<Variable>,
    pub attributes: Vec<String>,
    pub is_public: bool,
}
impl Struct {
    pub fn new(is_public: bool) -> Struct {
        Struct {
            name: "".to_owned(),
            members: Vec::new(),
            attributes: Vec::new(),
            is_public,
        }
    }
}

#[derive(Debug)]
pub struct Trait {
    pub name: String,
    pub functions: Vec<Function>,
    pub attributes: Vec<String>,
    pub is_public: bool,
}
impl Trait {
    pub fn new(is_public: bool) -> Trait {
        Trait {
            name: "".to_owned(),
            functions: Vec::new(),
            attributes: Vec::new(),
            is_public,
        }
    }

    pub fn get_last_fun(&mut self) -> &mut Function {
        // Note to future self. This will fail if self.functions.len() == 0 in a place where it shouldn't have been
        self.functions.last_mut().unwrap_or_else(|| {
            panic!(
                "Expected a function to be added into trait \"{:?}\", but there were no functions added to it",
                self.name
            )
        })
    }
}

#[derive(Debug)]
pub struct Impl {
    pub name: String,
    pub trait_name: Option<String>,
    pub functions: Vec<Function>,
    pub attributes: Vec<String>,
}
impl Impl {
    pub fn new() -> Impl {
        Impl {
            name: "".to_owned(),
            functions: Vec::new(),
            attributes: Vec::new(),
            trait_name: None,
        }
    }

    pub fn get_last_fun(&mut self) -> &mut Function {
        // Note to future self. This will fail if self.functions.len() == 0 in a place where it shouldn't have been
        self.functions.last_mut().unwrap_or_else(|| {
            panic!(
                "Expected a function to be added into trait \"{:?}\", but there were no functions added to it",
                self.name
            )
        })
    }
}
