use proc_macro::TokenStream;
// use quote::quote;
// use std::fs::File;
// use std::io::Write;

#[cfg(test)]
mod tests {
    #[test]
    fn it_works() {
        let result = 2 + 2;
        assert_eq!(result, 4);
    }
}

// Essentially a no-op
#[proc_macro_attribute]
pub fn shadow_gen(_attr: TokenStream, item: TokenStream) -> TokenStream {
    item
}

// #[proc_macro_derive(ShadowType, attributes(shadow_type))]
// pub fn shadow_gen(_item: TokenStream) -> TokenStream {
//     TokenStream::new()
// }

// #[proc_macro_derive(rs_ts)]
// pub fn hello_macro_derive(input: TokenStream) -> TokenStream {
//     // Construct a representation of Rust code as a syntax tree
//     // that we can manipulate

//     let now = std::time::SystemTime::now();
//     let mut data = format!("Time right now: {:?}", now);
//     let mut f = File::create("./testfile.txt").expect("Unable to create file");

//     let ast = syn::parse(input).expect("syn call failed");
//     data = format!("{:?} \n\n Input was: \n{:#?}", data, ast);

//     f.write_all(data.as_bytes()).expect("Unable to write data");

//     // Build the trait implementation
//     impl_rs_ts(&ast)
// }

// fn impl_rs_ts(ast: &syn::DeriveInput) -> TokenStream {
//     let name = &ast.ident;

//     let gen = quote! {
//         impl HelloMacro for #name {
//             fn hello_macro() {
//                 println!("Hello, Macro! My name is {}!", stringify!(#name));
//             }
//         }
//     };
//     gen.into()
// }
