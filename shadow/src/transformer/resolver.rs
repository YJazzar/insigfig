use crate::parser::parser_types::*;
use crate::rs_ts_types::requires_import;
use crate::rs_ts_types::rs_to_ts_type;
use crate::transformer::TSItem;
use std::collections::HashMap;
use std::path::PathBuf;

#[derive(Hash, Eq, PartialEq, Debug)]
pub struct IndexType {
    name: String,
    node_type: String,
}
impl IndexType {
    pub fn new(name: String, node_type: String) -> IndexType {
        // pre-process the name
        let name = rs_to_ts_type(name);

        IndexType { name, node_type }
    }

    pub fn get_type(node: &AstNode) -> String {
        match node {
            AstNode::Use(_node) => String::from("use"),
            AstNode::Function(_node) => String::from("function"),
            AstNode::Struct(_node) => String::from("struct"),
            AstNode::Trait(_node) => String::from("trait"),
            AstNode::Impl(_node) => String::from("impl"),
        }
    }
}

pub struct Resolver {
    // Key = exported object name, Value = path of exported type
    pub export_index: HashMap<IndexType, PathBuf>,
}
impl Resolver {
    pub fn new() -> Resolver {
        Resolver {
            export_index: HashMap::new(),
        }
    }

    pub fn resolve_all_items(&mut self, ts_items: &mut [TSItem]) {
        // let mut ts_items = ts_items; // Shadow variable to let it be mutably borrowed later

        // Build the index for all types
        for ts_item in ts_items.iter() {
            self.build_index(ts_item);
        }

        // Once the index is made, figure out what needs to import what
        for ts_item in ts_items.iter_mut() {
            self.resolve_ts_item(ts_item);
        }

        log::debug!("Index build: {:#?}", self.export_index);
    }

    fn build_index(&mut self, ts_item: &TSItem) {
        for node_temp in &ts_item.contents {
            // Figure out the exported type name
            let index_key = match node_temp {
                AstNode::Use(_node) => None,
                AstNode::Function(node) => Some(IndexType::new(node.name.to_owned(), IndexType::get_type(node_temp))),
                AstNode::Struct(node) => Some(IndexType::new(node.name.to_owned(), IndexType::get_type(node_temp))),
                AstNode::Trait(node) => Some(IndexType::new(node.name.to_owned(), IndexType::get_type(node_temp))),
                AstNode::Impl(node) => Some(IndexType::new(node.name.to_owned(), IndexType::get_type(node_temp))),
            };

            // Add the exported types to the index
            match index_key {
                None => (),
                Some(key) => {
                    self.export_index.insert(key, ts_item.ts_path.to_owned());
                }
            }
        }
    }

    fn resolve_ts_item(&mut self, ts_item: &mut TSItem) {
        // Store all the type names we are looking for
        let mut requested_imports: Vec<IndexType> = Vec::new();

        for node in &ts_item.contents {
            let mut requested_keys: Vec<IndexType> = match node {
                AstNode::Use(_node) => Vec::new(),
                AstNode::Function(node) => self.get_requested_types_function(node),
                AstNode::Struct(node) => self.get_requested_types_struct(node),
                AstNode::Trait(node) => self.get_requested_types_trait(node),
                AstNode::Impl(node) => self.get_requested_types_impl(node),
            };

            requested_imports.append(&mut requested_keys);
        }
        log::debug!("Requesting imports: {:#?}", requested_imports);
        log::debug!("current ts_item: {:#?}", ts_item);
        // Once all the import requests were collected, set the paths for the imports
        for import in requested_imports {
            if !requires_import(&import.name) {
                continue;
            }

            match self.export_index.get(&import) {
                None => (),
                Some(path) => {
                    // Avoid adding if it's from the local ts_item
                    if &ts_item.ts_path == path {
                        continue;
                    }

                    let formatted_import = (path.clone(), import.name);

                    // Avoid adding duplicates
                    if ts_item.imports.contains(&formatted_import) {
                        continue;
                    }

                    ts_item.imports.push(formatted_import);
                }
            }
        }

        log::debug!("Imports needed: {:#?}", ts_item.imports);
    }

    fn get_requested_types_function(&mut self, node: &Function) -> Vec<IndexType> {
        let mut req_types = Vec::new();

        // Go through all the parameters
        for param in &node.parameters {
            req_types.push(IndexType::new(
                param.expected_type.type_name.to_owned(),
                String::from("struct"),
            ))
        }

        // Do the same for return type
        match &node.return_type {
            None => (),
            Some(value) => req_types.push(IndexType::new(value.type_name.to_owned(), String::from("struct"))),
        }

        req_types
    }

    fn get_requested_types_struct(&mut self, node: &Struct) -> Vec<IndexType> {
        let mut req_types = Vec::new();

        // Go through all the struct members
        for param in &node.members {
            req_types.push(IndexType::new(
                param.expected_type.type_name.to_owned(),
                String::from("struct"),
            ))
        }

        req_types
    }

    fn get_requested_types_trait(&mut self, node: &Trait) -> Vec<IndexType> {
        let mut req_types = Vec::new();

        // Go through all the functions
        for func in &node.functions {
            req_types.append(&mut self.get_requested_types_function(func));
        }

        req_types
    }

    fn get_requested_types_impl(&mut self, node: &Impl) -> Vec<IndexType> {
        let mut req_types = Vec::new();

        // Go through all the functions
        for func in &node.functions {
            req_types.append(&mut self.get_requested_types_function(func));
        }

        req_types
    }
}
