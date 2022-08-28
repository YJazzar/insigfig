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
        self.extract_items(file_items)
    }

    // Basically a match tree to call the correct parse function
    fn extract_items(&mut self, file: syn::File) {
        log::info!("\t ==> syn successfully parsed the file");
        // log::info!("{:#?}", file);

        for item in file.items {
            match item {
                Item::Use(_) => (), // Nothing to do here? I'm hoping I don't need to parse these and resolve the actual paths, and instead I can just search the AST by keyword
                Item::Const(_) => (),
                Item::Enum(enum_item) => self.parse_enum(enum_item),
                Item::ExternCrate(_) => (),
                Item::Fn(function) => self.parse_fn(function),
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

    fn parse_fn(&self, function: syn::ItemFn) {
        // First get the shadow_gen marker, and exit if not found
        let gen_attr = get_shadow_gen_attr(&function.attrs);
        if gen_attr.is_none() {
            return;
        }
        let gen_attr = gen_attr.unwrap();

        // Get the name of the function
        let name = function.sig.ident.to_string();
        log::info!("{:#?}", function);
    }

    fn parse_enum(&self, enum_item: syn::ItemEnum) {
        // log::info!("{:#?}", enum_item);
        let gen_attr = get_shadow_gen_attr(&enum_item.attrs);
        if gen_attr.is_none() {
            return;
        }

        let gen_attr = gen_attr.unwrap();
        log::info!("{:#?}", enum_item);
    }

    fn parse_struct(&self, struct_item: syn::ItemStruct) {
        // log::info!("{:#?}", struct_item);
        let gen_attr = get_shadow_gen_attr(&struct_item.attrs);
        if gen_attr.is_none() {
            return;
        }

        let gen_attr = gen_attr.unwrap();
        log::info!("{:#?}", struct_item);
    }
}
