use std::fs::DirEntry;
use std::fs::File;
use std::io::Read;

use syn::Item;

use crate::parser::helper::get_shadow_gen_attr;
use crate::shadow_types::ShadowItem;

mod helper;

pub struct Parser {
    shadow_items: Vec<ShadowItem>,
}
impl Parser {
    pub fn new() -> Parser {
        Parser {
            shadow_items: Vec::new(),
        }
    }

    pub fn next_file(&mut self, file_path: DirEntry) {
        log::info!("-------------------------------------------------------------");
        log::info!("parsing the file: {:?}", file_path);

        // parse using syn
        let mut file = File::open(&file_path.path()).expect("Unable to open a file");

        let mut src = String::new();
        file.read_to_string(&mut src).expect("Unable to read file");

        let file_items = syn::parse_file(&src).expect("Unable to parse file");
        self.extract_items(file_items, &file_path)
    }

    // Basically a match tree to call the correct parse function
    fn extract_items(&mut self, file: syn::File, file_path: &DirEntry) {
        log::info!("\t ==> syn successfully parsed the file");
        // log::info!("{:#?}", file);

        for item in file.items {
            match item {
                Item::Use(_) => (), // Nothing to do here? I'm hoping I don't need to parse these and resolve the actual paths, and instead I can just search the AST by keyword
                Item::Const(_) => (),
                Item::Enum(enum_item) => self.parse_enum(enum_item),
                Item::ExternCrate(_) => (),
                Item::Fn(function) => self.parse_fn(function, file_path),
                Item::ForeignMod(_) => (),
                Item::Impl(_) => (),
                Item::Macro(_) => (),
                Item::Macro2(_) => (),
                Item::Mod(_) => (),
                Item::Static(_) => (),
                Item::Struct(struct_item) => self.parse_struct(struct_item),
                Item::Trait(_) => (),
                Item::TraitAlias(_) => (),
                Item::Type(_) => (),
                Item::Union(_) => (),
                Item::Verbatim(_) => (),
                _ => {
                    log::error!("Unhandled item type found: {:#?}", item);
                }
            }
        }
        // match syn::File { shebang: (), attrs: (), items: () }
    }

    // Called for every function read in by syn. Pushes a new item if it's something we care about
    fn parse_fn(&mut self, function: syn::ItemFn, file_path: &DirEntry) {
        // First get the shadow_gen marker, and exit if not found
        let gen_attr = get_shadow_gen_attr(&function.attrs);
        if gen_attr.is_none() {
            return;
        }
        log::info!("{:#?}", gen_attr);
        let (shadow_gen_attr, shadow_type) = gen_attr.unwrap();

        // Get the name of the function
        let name = function.sig.ident.to_string();
        log::info!("{:#?}", function);
        // self.parse_fn_args(&function);

        self.shadow_items.push(ShadowItem {
            rust_path: file_path.path(),
            name,
            shadow_options: shadow_gen_attr,
            inner_item: shadow_type,
        })
    }

    // Called for every enum read in by syn
    fn parse_enum(&self, enum_item: syn::ItemEnum) {
        // log::info!("{:#?}", enum_item);
        let gen_attr = get_shadow_gen_attr(&enum_item.attrs);
        if gen_attr.is_none() {
            return;
        }

        let gen_attr = gen_attr.unwrap();
        log::info!("{:#?}", enum_item);
    }

    // Called for every struct read in by syn
    fn parse_struct(&self, struct_item: syn::ItemStruct) {
        // log::info!("{:#?}", struct_item);
        let gen_attr = get_shadow_gen_attr(&struct_item.attrs);
        if gen_attr.is_none() {
            return;
        }

        let gen_attr = gen_attr.unwrap();
        log::info!("{:#?}", struct_item);
    }

    // fn parse_fn_args(&self, function: &syn::ItemFn) {
    //     let args = &function.sig.inputs;

    //     let mut extracted_args = HashMap::new();

    //     for arg in args {
    //         match arg {
    //             // Receiver type is only for self arguments, which we will ignore for now unless in the future we need to use them
    //             syn::FnArg::Receiver(_) => {}
    //             syn::FnArg::Typed(typed) => {
    //                 if let syn::Pat::Ident(arg_name) = typed.pat.as_ref() {
    //                     extracted_args.insert(arg_name.to_owned(), self.parse_type_path(typed.ty.as_ref()));
    //                 }
    //             }
    //         }
    //     }
    // }

    // fn parse_type_path(&self, type_path: &syn::TypePath) -> String {
    //     String::from("sdsad")
    // }
}
