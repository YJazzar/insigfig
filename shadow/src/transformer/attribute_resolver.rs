use std::path::{Path, PathBuf};

const ATTR_SHADOW_GEN: &str = "#[shadow_gen";

#[derive(Debug)]
pub struct AttributeMetaData {
    pub output_path: Option<String>,
}

pub struct AttributeResolver;
impl AttributeResolver {
    pub fn contains_allowed_attribute(node_attributes: &Vec<String>) -> bool {
        if node_attributes.is_empty() {
            return false;
        }

        for node_attribute in node_attributes {
            if node_attribute.starts_with(ATTR_SHADOW_GEN) {
                return true;
            }
        }

        log::debug!("skipping attributes: {:?}", node_attributes);
        false
    }

    // Accepts all of the node attributes in one go and creates one big meta-data object
    pub fn get_meta_data(node_attributes: &Vec<String>) -> AttributeMetaData {
        let mut metadata = AttributeMetaData { output_path: None };

        for attribute in node_attributes {
            if attribute.starts_with(ATTR_SHADOW_GEN) {
                AttributeResolver::parse_shadow_gen(attribute, &mut metadata);
            }
        }
        log::debug!("metadata: {:?}", metadata);
        metadata
    }

    fn parse_shadow_gen(attribute: &String, metadata: &mut AttributeMetaData) {
        if attribute.contains("()") || (!attribute.contains('(') && !attribute.contains(')')) {
            return;
        }

        // Error state: Have one parenthesis but not the other
        if (attribute.contains('(') && !attribute.contains(')')) || (!attribute.contains('(') && attribute.contains(')')) {
            panic!("Incorrectly formatted attribute: {:?}", attribute);
        }

        let paren_indices = (
            attribute.chars().position(|c| c == '(').unwrap(),
            attribute.chars().position(|c| c == ')').unwrap(),
        );
        let arguments: Vec<&str> = (&attribute[paren_indices.0 + 1..paren_indices.1]).split(',').collect();
        log::debug!("Arguments: {:?}", arguments);

        for arg in arguments {
            if arg.starts_with("Output=") {
                metadata.output_path = Some(arg[8..arg.len() - 1].to_owned()); // String the prefix and the quotes
                continue;
            }
            panic!("Unknown argument to the #[shadow_gen] attribute: {:?}", arg);
        }
    }

    pub fn convert_relative_path(relative_path: &String, root_path: &Path) -> PathBuf {
        let mut abs_path = root_path.to_path_buf();

        // Check if the first character is a '/' (this makes PathBuf think it's an absolute path when pushing it)
        if let Some(stripped_path) = relative_path.strip_prefix('/') {
            abs_path.push(stripped_path);
        } else {
            abs_path.push(relative_path);
        }

        abs_path.set_extension("ts");
        abs_path
    }
}
