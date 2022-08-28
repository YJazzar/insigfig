use std::collections::HashMap;

use syn::{Attribute, Error};

// macro name
const SHADOW_GEN: &str = "shadow_gen";

// Parameters available to the shadow_gen macro. Note that they are case sensitive!
// 1. The generation type. Most of the time shouldn't have to worry about this
const GEN_TYPE: &str = "GenType";
const GEN_TYPE_INTERFACE: &str = "Interface";
const GEN_TYPE_ENDPOINT: &str = "Endpoint";

// 2. Where to output the generated code
const OUTPUT: &str = "Output";

// 3. For API endpoints, specify the request type
const REQ_TYPE: &str = "ReqType";
const REQ_TYPE_GET: &str = "Get";
const REQ_TYPE_POST: &str = "Post";

// 4. For API endpoints, specify the body and response type (if applicable)
const BODY: &str = "Body";
const RESPONSE: &str = "Response";

// Options accepted for GEN_TYPE

#[derive(Debug, PartialEq)]
pub enum RequestType {
    Post,
    Get,
}

#[derive(Debug)]
pub struct EndPoint {
    req_type: RequestType,
    body: Option<String>,
    response: Option<String>,
}

#[derive(Debug)]
pub struct Interface {}

#[derive(Debug)]
pub enum GenType {
    ENDPOINT(EndPoint),
    INTERFACE(Interface),
}

#[derive(Debug)]
pub struct ShadowGenAttr {
    // Defaults to INTERFACE type unless specified otherwise
    pub gen_type: GenType,
    pub output_file: Option<String>,
    // Stores the raw input found while parsing the macro
    pub raw_params: HashMap<String, String>,
}

// Only responsible for getting the attribute struct that shadow_gen lives in
pub fn get_shadow_gen_attr(attributes: &Vec<syn::Attribute>) -> Option<ShadowGenAttr> {
    for attr in attributes {
        for path_segment in &attr.path.segments {
            let ident = path_segment.ident.to_string();
            log::info!("macro extracted: {:#?}", ident);

            if ident == SHADOW_GEN {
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
    let mut output_file = None;
    let mut gen_type = GenType::INTERFACE(Interface {});
    let raw_params = get_raw_params(gen_attr)?;

    // Once all the parameters are added to the hashmap, then put them into the actual shadow gen struct
    for (name, value) in &raw_params {
        if name == OUTPUT {
            output_file = Some(value.to_owned());
            continue;
        }

        if name == GEN_TYPE {
            gen_type = match &value[..] {
                GEN_TYPE_INTERFACE => GenType::INTERFACE(get_interface_info(&raw_params)),
                GEN_TYPE_ENDPOINT => GenType::ENDPOINT(get_endpoint_info(&raw_params)),
                _ => {
                    // Log an error, maybe I'll look at it in the future... or not
                    log::error!("(Thrown inside parser::parse_shadow_gen_attr) Expected either \"interface\" or \"endpoint\" type, but found this nonsense instead: {}", value);
                    GenType::INTERFACE(get_interface_info(&raw_params))
                }
            };
            continue;
        }

        if name == REQ_TYPE {
            gen_type = GenType::ENDPOINT(get_endpoint_info(&raw_params));
        }

        log::error!(
            "(Thrown inside parser::parse_shadow_gen_attr) Did not recognize the parameter name: {}",
            name
        )
    }

    return Ok(ShadowGenAttr {
        gen_type,
        output_file,
        raw_params,
    });
}

// Created for later use (if the need arises)
fn get_interface_info(_params: &HashMap<String, String>) -> Interface {
    // for (name, value) in params {
    //     match &name[..] {
    //         _ => {}
    //     }
    // }

    Interface {}
}

fn get_endpoint_info(params: &HashMap<String, String>) -> EndPoint {
    let mut req_type = None;
    let mut body = None;
    let mut response = None;

    // Go through the parameters
    for (name, value) in params {
        match &name[..] {
            REQ_TYPE if value == REQ_TYPE_GET => {
                req_type = Some(RequestType::Get);
            }
            REQ_TYPE if value == REQ_TYPE_POST => {
                req_type = Some(RequestType::Post);
            }
            BODY => {
                body = Some(value.to_owned());
            }
            RESPONSE => {
                response = Some(value.to_owned());
            }
            _ => {}
        }
    }

    if req_type.is_none() {
        log::error!("(Thrown inside parser::parse_shadow_gen_attr::get_endpoint_info) Could not figure out the endpoint type. Panicking...");
        panic!("(Thrown inside parser::parse_shadow_gen_attr::get_endpoint_info) Could not figure out the endpoint type. Panicking...");
    }

    EndPoint {
        req_type: req_type.unwrap(),
        body,
        response,
    }
}

// Given a ShadowGenAttr, read in the syn macro structure and return a hashmap of all the parameters
fn get_raw_params(gen_attr: &Attribute) -> Result<HashMap<String, String>, Error> {
    let mut raw_params = HashMap::new();

    // Contains the parent macro things, not useful on it's own without going into the nested Meta structs
    // NOTE: If you want to see a sample Meta structure, look at the bottom of this file
    let parent_meta = gen_attr.parse_meta()?;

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

                            raw_params.insert(param_name, param_value);
                        }
                    }
                }
            }
        }
    }

    return Ok(raw_params);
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
            if let GenType::INTERFACE(interface_type) = attr.gen_type {
            } else {
                assert!(false, "Expected an interface type, found this instead: {:?}", attr.gen_type)
            }
            assert!(attr.output_file.is_none());
        } else {
            unreachable!("Could not extract the enum");
        }
    }

    // Check if the shadow_gen macro is retrieved when it exists
    #[test]
    fn get_params_from_shadow_macro() {
        let test_enum = r#"
            #[shadow_gen(Output = "test", GenType="Endpoint", ReqType="Get")]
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
            if let GenType::ENDPOINT(endpoint_type) = attr.gen_type {
                assert!(endpoint_type.req_type == RequestType::Get);
                assert!(endpoint_type.response.is_none());
                assert!(endpoint_type.body.is_none());
            } else {
                assert!(false, "Expected an endpoint type, found this instead: {:?}", attr.gen_type)
            }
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
