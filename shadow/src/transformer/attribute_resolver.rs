use std::path::PathBuf;

const ATTR_CREATE_SHADOW: &str = "#[create_shadow";

#[derive(Debug)]
pub struct AttributeMetaData {
    pub output_path: Option<String>,
}

pub struct AttributeResolver;
impl AttributeResolver {
    pub fn contains_allowed_attribute(node_attributes: &Vec<String>) -> bool {
        if node_attributes.len() == 0 {
            return false;
        }

        for node_attribute in node_attributes {
            if node_attribute.starts_with(ATTR_CREATE_SHADOW) {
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
            if attribute.starts_with(ATTR_CREATE_SHADOW) {
                AttributeResolver::parse_create_shadow(attribute, &mut metadata);
            }
        }
        log::debug!("metadata: {:?}", metadata);
        return metadata;
    }

    fn parse_create_shadow(attribute: &String, metadata: &mut AttributeMetaData) {
        if attribute.contains("()") || (!attribute.contains("(") && !attribute.contains(")")) {
            return;
        }

        // Error state: Have one parenthesis but not the other
        if (attribute.contains("(") && !attribute.contains(")")) || (!attribute.contains("(") && attribute.contains(")")) {
            panic!("Incorrectly formatted attribute: {:?}", attribute);
        }

        let paren_indices = (attribute.chars().position(|c| c == '(').unwrap(), attribute.chars().position(|c| c == ')').unwrap());
        let arguments: Vec<&str> = (&attribute[paren_indices.0+1 .. paren_indices.1]).split(",").collect();
        log::debug!("Arguments: {:?}", arguments);

        for arg in arguments {
            if arg.starts_with("Output=") {
                metadata.output_path = Some(arg[8..arg.len()-1].to_owned()); // String the prefix and the quotes
                continue;
            }
            panic!("Unknown argument to the #[create_shadow] attribute: {:?}", arg);
        }
    }

    pub fn convert_relative_path(relative_path: &String, root_path: &PathBuf) -> PathBuf {
        let mut abs_path = root_path.clone();

        // Check if the first character is a '/' (this makes PathBuf think it's an absolute path when pushing it)
        if relative_path.chars().next().unwrap() == '/' {
            abs_path.push(&relative_path[1..]);
        } else {
            abs_path.push(relative_path);
        }

        abs_path.set_extension("ts");
        abs_path
    }
}
