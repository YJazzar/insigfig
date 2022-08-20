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

    return None;
}
