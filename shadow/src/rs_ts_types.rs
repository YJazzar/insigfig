// TODO: make sure to check for "Option<"
pub fn rs_to_ts_type(type_name: String) -> String {
    if type_name.contains("Vec<") && type_name.ends_with(">") {
        let i = type_name.chars().position(|c| c == '<').unwrap() + 1;
        return String::from(&type_name[i..type_name.len() - 1]);
    }

    if type_name == "String" || type_name == "str" || type_name == "std::string::String" {
        return String::from("string");
    }

    match &type_name[..] {
        "i8" => String::from("number"),
        "i16" => String::from("number"),
        "i32" => String::from("number"),
        "i64" => String::from("number"),
        "i128" => String::from("number"),
        "isize" => String::from("number"),
        "u8" => String::from("number"),
        "u16" => String::from("number"),
        "u32" => String::from("number"),
        "u64" => String::from("number"),
        "u128" => String::from("number"),
        "usize" => String::from("number"),
        "f32" => String::from("number"),
        "f64" => String::from("number"),
        "bool" => String::from("boolean"),
        _ => type_name,
    }
}

pub fn extract_full_ts_type(type_name: String) -> String {
    // First get the the real type
    let mut qualified_type = rs_to_ts_type(type_name.to_owned());

    // Check if array
    if type_name.contains("Vec<") && type_name.ends_with(">") {
        qualified_type.push_str("[]");
    }

    // Check if it's a pointer (might be null)
    if type_name.contains("Box<") && type_name.ends_with(">") {
        qualified_type.push_str(" | undefined");
    }

    // Check if it's an option (might be null)
    if type_name.contains("Option<") && type_name.ends_with(">") {
        qualified_type.push_str(" | undefined");
    }

    return qualified_type;
}

pub fn requires_import(type_name: &String) -> bool {
    let type_name = rs_to_ts_type(type_name.to_owned());

    match &type_name[..] {
        "string" => false,
        "number" => false,
        "boolean" => false,
        _ => true,
    }
}
