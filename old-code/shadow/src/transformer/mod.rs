use crate::files::path_to_string;
use crate::parser::parser_types::*;
use crate::transformer::resolver::Resolver;
use crate::transformer::sorter::Sorter;
use crate::Config;
use std::path::PathBuf;

pub mod attribute_resolver;
mod resolver;
mod sorter;

pub struct Transformer;
impl Transformer {
    pub fn convert_to_ts_item(root_ast: Vec<Item>, config: &Config) -> Vec<TSItem> {
        let mut sorter = Sorter::new(PathBuf::from(&path_to_string(&config.output_dir)));
        let mut default_ts_export_path;

        // Sorting step
        // Basically flattens out the AST until each "ts_item" represents a file
        for item in root_ast {
            // Figure out a "default" path to export the TS nodes (used when the node doesn't have an attribute specifying where to place it)
            let paths = (
                &path_to_string(&item.rust_path),
                &path_to_string(&config.src_dir),
                &path_to_string(&config.output_dir),
            );
            default_ts_export_path = PathBuf::from(str::replace(paths.0, paths.1, paths.2));
            default_ts_export_path.set_extension("ts");

            sorter.sort_item(item, default_ts_export_path);
        }

        //  Resolving imports and types
        let mut ts_items = sorter.ts_items;
        Resolver::new().resolve_all_items(&mut ts_items);

        ts_items
    }
}
