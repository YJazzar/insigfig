use syn::Attribute;

// Only responsible for getting the attribute struct that shadow_gen lives in
pub fn retrieve_shadow_gen(attributes: &Vec<syn::Attribute>) -> Option<&Attribute> {
    for attr in attributes {
        for path_segment in &attr.path.segments {
            let ident = path_segment.ident.to_string();
            log::info!("macro extracted: {:#?}", ident);

            if ident == "shadow_gen" {
                return Some(attr);
            }
        }
    }

    None
}

#[cfg(test)]
mod tests {
    use crate::parser::helper::*;

    // Check if the shadow_gen macro is retrieved when it exists
    #[test]
    fn get_shadow_macro_when_exists() {
        let test_enum = r#"
            #[shadow_gen(Output = "test")]
            enum test {
                One, 
                Two, 
                Three
            }
        "#;

        // Parse the file
        let file_items = syn::parse_file(&test_enum).expect("Unable to parse text enum");
        assert_eq!(file_items.items.len(), 1);

        if let syn::Item::Enum(parsed_enum) = file_items.items.get(0).unwrap() {
            let attr = retrieve_shadow_gen(&parsed_enum.attrs);
            assert!(
                attr.is_some(),
                "Failed to confirm that #[shadow_gen] exists when it should have: {:#?}",
                attr
            )
        } else {
            assert!(false, "Could not extract the enum");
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
        let file_items = syn::parse_file(&test_fn).expect("Unable to parse text enum");
        assert_eq!(file_items.items.len(), 1);

        if let syn::Item::Fn(parsed_fn) = file_items.items.get(0).unwrap() {
            let attr = retrieve_shadow_gen(&parsed_fn.attrs);
            assert!(
                attr.is_none(),
                "Failed to confirm that #[shadow_gen] exists when it should have: {:#?}",
                attr
            )
        } else {
            assert!(false, "Could not extract the enum");
        }
    }
}
