use crate::parser::parser_types::*;
use crate::transformer::attribute_resolver::AttributeMetaData;
use crate::transformer::Item;
use crate::transformer::TSItem;
use std::path::PathBuf;

use crate::transformer::attribute_resolver::AttributeResolver;

pub struct Sorter {
    pub ts_items: Vec<TSItem>,
    pub root_path: PathBuf, // The root path of all TSItems
}
impl Sorter {
    pub fn new(root_path: PathBuf) -> Sorter {
        Sorter {
            ts_items: Vec::new(),
            root_path: root_path,
        }
    }

    pub fn sort_item(&mut self, item: Item, default_ts_export_path: PathBuf) {
        // Call the correct transform function for each node in item
        for node in item.contents {
            match node {
                AstNode::Use(_node) => (),
                AstNode::Function(node) => self.sort_function(node, &default_ts_export_path),
                AstNode::Struct(node) => self.sort_struct(node, &default_ts_export_path),
                AstNode::Trait(node) => self.sort_trait(node, &default_ts_export_path),
                AstNode::Impl(node) => self.sort_impl(node, &default_ts_export_path),
            };
        }

        log::trace!("Done Item... current ts_items: {:#?} \n\n", self.ts_items);

        TSItem::new(item.rust_path);
    }

    fn sort_function(&mut self, node: Function, default_path: &PathBuf) {
        let metadata = AttributeResolver::get_meta_data(&node.attributes);
        log::trace!("node attr: {:?}", node.attributes);

        self.sort_node(AstNode::Function(node), metadata, default_path);
    }

    fn sort_struct(&mut self, node: Struct, default_path: &PathBuf) {
        let metadata = AttributeResolver::get_meta_data(&node.attributes);
        log::trace!("node attr: {:?}", node.attributes);

        self.sort_node(AstNode::Struct(node), metadata, default_path);
    }

    fn sort_trait(&mut self, node: Trait, default_path: &PathBuf) {
        let metadata = AttributeResolver::get_meta_data(&node.attributes);
        log::trace!("node attr: {:?}", node.attributes);

        self.sort_node(AstNode::Trait(node), metadata, default_path);
    }

    fn sort_impl(&mut self, node: Impl, default_path: &PathBuf) {
        let metadata = AttributeResolver::get_meta_data(&node.attributes);
        log::trace!("node attr: {:?}", node.attributes);

        self.sort_node(AstNode::Impl(node), metadata, default_path);
    }

    // Helper function... takes care of putting the node in the correct ts_item
    fn sort_node(&mut self, node: AstNode, node_metadata: AttributeMetaData, default_path: &PathBuf) {
        let path: PathBuf;
        if node_metadata.output_path.is_some() {
            // Transform the partial path to a full qualified path
            path = AttributeResolver::convert_relative_path(&node_metadata.output_path.unwrap(), &self.root_path);
        } else {
            path = default_path.clone();
        }

        // Search all the current TSItems to see if they have a path similar to the computed one
        for ts_item in &mut self.ts_items {
            if ts_item.ts_path == path {
                ts_item.contents.push(node);
                return;
            }
        }

        log::info!("Added new TSItem with path: {:?}", path);

        // Create a new item otherwise
        let mut new_item = TSItem::new(path);
        new_item.contents.push(node);
        self.ts_items.push(new_item);
    }
}
