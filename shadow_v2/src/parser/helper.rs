use std::collections::HashMap;

use syn::{Attribute, __private::quote::__private::TokenTree, token::Group, Error};

#[derive(Debug, PartialEq)]
pub enum GenType {
    ENDPOINT,
    INTERFACE,
}

#[derive(Debug)]
pub struct ShadowGenAttr {
    pub gen_type: GenType, // Default to INTERFACE type unless specified otherwise
    pub output_file: Option<String>,
}

// Only responsible for getting the attribute struct that shadow_gen lives in
pub fn get_shadow_gen_attr(attributes: &Vec<syn::Attribute>) -> Option<ShadowGenAttr> {
    for attr in attributes {
        for path_segment in &attr.path.segments {
            let ident = path_segment.ident.to_string();
            log::info!("macro extracted: {:#?}", ident);

            if ident == "shadow_gen" {
                return match parse_shadow_gen_attr(attr) {
                    Ok(attr) => Some(attr),
                    Err(_) => None,
                };
            }
        }
    }

    None
}

// Given a syn::Attribute, parse it into a ShadowGenAttr type
fn parse_shadow_gen_attr(gen_attr: &Attribute) -> Result<ShadowGenAttr, Error> {
    let mut result = ShadowGenAttr {
        gen_type: GenType::INTERFACE,
        output_file: None,
    };

    // Contains the parent macro things, not useful on it's own without going into the nested Meta structs
    // NOTE: If you want to see a sample Meta structure, look at the bottom of this file
    let parent_meta = gen_attr.parse_meta()?;

    let mut parsed_params = HashMap::new();

    match parent_meta {
        // Don't think we'll find anything here (we can make this assumption because I'm the one designing this macro lol)
        syn::Meta::Path(_) => {}
        syn::Meta::NameValue(_) => todo!(),

        // All of the info we care about should be here
        syn::Meta::List(meta_list) => {
            for sub_meta in meta_list.nested {
                match sub_meta {
                    // Don't think we care about literals (like Commas)
                    syn::NestedMeta::Lit(_) => {}

                    // parameter_meta will be a meta object (specifically a Meta::NameValue) that contains the parameter's name and value
                    syn::NestedMeta::Meta(parameter_meta) => {
                        if let syn::Meta::NameValue(name_value) = parameter_meta {
                            let param_name = name_value
                                .path
                                .segments
                                .first()
                                .expect("Expected a parameter name inside a shadow_gen macro, but found nothing")
                                .ident
                                .to_string();
                            let param_value = match name_value.lit {
                                syn::Lit::Str(val) => val.value(),
                                syn::Lit::Int(val) => val.token().to_string(),
                                syn::Lit::Char(val) => val.value().to_string(),
                                syn::Lit::Float(val) => val.token().to_string(),
                                syn::Lit::Bool(val) => val.value().to_string(),
                                syn::Lit::ByteStr(val) => val.token().to_string(),
                                syn::Lit::Byte(val) => val.token().to_string(),
                                syn::Lit::Verbatim(_) => todo!(), // Don't know what this is
                            };

                            parsed_params.insert(param_name.to_ascii_lowercase(), param_value.to_ascii_lowercase());
                        }
                    }
                }
            }
        }
    }

    // Once all the parameters are added to the hashmap, then put them into the actual shadow gen struct
    for (name, value) in &parsed_params {
        if name == "output" {
            result.output_file = Some(value.to_owned());
        }

        if name == "type" {
            result.gen_type = match &value[..] {
                "interface" => GenType::INTERFACE,
                "endpoint" => GenType::ENDPOINT,
                _ => {
                    // Log an error, maybe I'll look at it in the future... or not
                    log::error!("(Thrown inside parser::parse_shadow_gen_attr) Expected either \"interface\" or \"endpoint\" type, but found this nonsense instead: {}", value);
                    GenType::INTERFACE
                }
            }
        }
    }

    return Ok(result);
}

#[cfg(test)]
mod tests {
    use crate::parser::helper::*;

    // Check if the shadow_gen macro is retrieved when it exists
    #[test]
    fn get_shadow_macro_when_exists() {
        let test_enum = r#"
            #[shadow_gen]
            enum test {
                One, 
                Two, 
                Three
            }
        "#;

        // Parse the file
        let file_items = syn::parse_file(test_enum).expect("Unable to parse text enum");
        assert_eq!(file_items.items.len(), 1);

        if let syn::Item::Enum(parsed_enum) = file_items.items.get(0).unwrap() {
            let attr = get_shadow_gen_attr(&parsed_enum.attrs);
            assert!(
                attr.is_some(),
                "Failed to confirm that #[shadow_gen] exists when it should have: {:#?}",
                attr
            );
            let attr = attr.unwrap();
            assert!(attr.gen_type == GenType::INTERFACE);
            assert!(attr.output_file.is_none());
        } else {
            unreachable!("Could not extract the enum");
        }
    }

    // Check if the shadow_gen macro is retrieved when it exists
    #[test]
    fn get_params_from_shadow_macro() {
        let test_enum = r#"
            #[shadow_gen(Output = "test", type="Endpoint")]
            enum test {
                One, 
                Two, 
                Three
            }
        "#;

        // Parse the file
        let file_items = syn::parse_file(test_enum).expect("Unable to parse text enum");
        assert_eq!(file_items.items.len(), 1);

        if let syn::Item::Enum(parsed_enum) = file_items.items.get(0).unwrap() {
            let attr = get_shadow_gen_attr(&parsed_enum.attrs);

            // Make sure a ShadowGenAttr struct was returned
            assert!(
                attr.is_some(),
                "Failed to confirm that #[shadow_gen] exists when it should have: {:#?}",
                attr
            );
            let attr = attr.unwrap();

            // Confirm that the parameters were successfully extracted
            assert!(attr.gen_type == GenType::ENDPOINT);
            assert!(attr.output_file == Some("test".to_owned()));
        } else {
            unreachable!("Could not extract the enum");
        }
    }

    // Check if the shadow_gen macro is NOT retrieved when it doesn't exists
    #[test]
    fn get_shadow_macro_when_not_exists() {
        let test_fn = r#"
            fn test_fn(t: &mut String) {
                println!("{}", t);
            }
        "#;

        // Parse the file
        let file_items = syn::parse_file(test_fn).expect("Unable to parse text enum");
        assert_eq!(file_items.items.len(), 1);

        if let syn::Item::Fn(parsed_fn) = file_items.items.get(0).unwrap() {
            let attr = get_shadow_gen_attr(&parsed_fn.attrs);
            assert!(
                attr.is_none(),
                "Failed to confirm that #[shadow_gen] exists when it should have: {:#?}",
                attr
            )
        } else {
            unreachable!("Could not extract the enum");
        }
    }
}

// List(
//     MetaList {
//         path: Path {
//             leading_colon: None,
//             segments: [
//                 PathSegment {
//                     ident: Ident(
//                         shadow_gen,
//                     ),
//                     arguments: None,
//                 },
//             ],
//         },
//         paren_token: Paren,
//         nested: [
//             Meta(
//                 NameValue(
//                     MetaNameValue {
//                         path: Path {
//                             leading_colon: None,
//                             segments: [
//                                 PathSegment {
//                                     ident: Ident(
//                                         Output,
//                                     ),
//                                     arguments: None,
//                                 },
//                             ],
//                         },
//                         eq_token: Eq,
//                         lit: Str(
//                             LitStr {
//                                 token: "test",
//                             },
//                         ),
//                     },
//                 ),
//             ),
//             Comma,
//             Meta(
//                 NameValue(
//                     MetaNameValue {
//                         path: Path {
//                             leading_colon: None,
//                             segments: [
//                                 PathSegment {
//                                     ident: Ident(
//                                         tyfy,
//                                     ),
//                                     arguments: None,
//                                 },
//                             ],
//                         },
//                         eq_token: Eq,
//                         lit: Int(
//                             LitInt {
//                                 token: 786,
//                             },
//                         ),
//                     },
//                 ),
//             ),
//         ],
//     },
// )
