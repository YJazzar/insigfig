use crate::parser::parser_types::*;
use std::fs::create_dir_all;
use std::fs::File;
use std::fs::OpenOptions;
use std::io::prelude::*;
use std::io::BufReader;
use std::io::BufWriter;
use std::path::PathBuf;
use std::sync::Arc;

pub const SECTION_IMPORT_START: &str = "/** AUTOGENMARKER - IMPORT SECTION START **/";
pub const SECTION_IMPORT_END: &str = "/** AUTOGENMARKER - IMPORT SECTION END **/";
pub const SECTION_TYPES_START: &str = "/** AUTOGENMARKER - TYPES SECTION START **/";
pub const SECTION_TYPES_END: &str = "/** AUTOGENMARKER - TYPES SECTION END **/";

mod export_function;
mod export_impl;
mod export_struct;
mod export_trait;
mod export_ts_imports;

type OldFileContents = (Option<Vec<String>>, Option<Vec<String>>, Option<Vec<String>>);

pub struct Exporter;
impl Exporter {
    pub fn export_all(ts_items: Vec<TSItem>) {
        for item in ts_items {
            let item_ref = Arc::new(item);
            match Exporter::export_item(&item_ref.clone()) {
                Ok(()) => {
                    log::info!("Successfully exported the item: {}", &item_ref.ts_path.to_str().unwrap())
                }
                Err(error) => {
                    log::error!("Error writing out the item: {:#?}", &item_ref);
                    log::error!("Error details: {:#?}", error);
                }
            }
        }
    }

    fn export_item(ts_item: &TSItem) -> Result<(), std::io::Error> {
        let (section1, section2, section3) = Exporter::read_old_file(&ts_item.ts_path);

        // Create the directory
        let mut dir = ts_item.ts_path.clone();
        dir.pop();
        create_dir_all(&dir).unwrap_or_else(|_| panic!("Could not create the directory: {:?}", dir));

        // Print out the sections:
        let file = OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .open(&ts_item.ts_path)
            .unwrap_or_else(|_| panic!("Could not open the file {:?}", &ts_item.ts_path));
        let mut buf_writer = BufWriter::new(file);

        Exporter::write_section(section1, &mut buf_writer)?;
        writeln!(buf_writer, "{}", SECTION_IMPORT_START)?;
        Exporter::export_imports(ts_item, &mut buf_writer)?; // Write out all the imports
        writeln!(buf_writer, "{}", SECTION_IMPORT_END)?;
        Exporter::write_section(section2, &mut buf_writer)?;
        writeln!(buf_writer, "{}", SECTION_TYPES_START)?;
        Exporter::export_ts_contents(ts_item, &mut buf_writer)?;
        writeln!(buf_writer, "{}", SECTION_TYPES_END)?;
        Exporter::write_section(section3, &mut buf_writer)?;

        log::info!("Exporting item {:#?}", ts_item);
        Ok(())
    }

    fn export_ts_contents<T: Write>(ts_item: &TSItem, buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        for node in ts_item.contents.iter() {
            match node {
                AstNode::Use(_node) => (),
                AstNode::Function(node) => Exporter::export_function(node, buf_writer)?,
                AstNode::Struct(node) => Exporter::export_struct(node, buf_writer)?,
                AstNode::Trait(node) => Exporter::export_trait(node, buf_writer)?,
                AstNode::Impl(node) => Exporter::export_impl(node, buf_writer)?,
            };
        }
        Ok(())
    }

    fn read_old_file(path: &PathBuf) -> OldFileContents {
        // First, check if the file exists
        if !path.exists() {
            return (None, None, None);
        }

        let mut section1 = Vec::new(); // Anything before SECTION_ONE_START
        let mut section2 = Vec::new(); // Anything after SECTION_ONE_START but before SECTION_TWO_START
        let mut section3 = Vec::new(); // Anything after SECTION_TWO_END
        let mut reading_section = 1;

        let file = File::open(path).unwrap_or_else(|_| panic!("Could not open the file {:?}", path));
        let buf_reader = BufReader::new(file);
        let mut line;
        for line_result in buf_reader.lines() {
            line = line_result.unwrap();

            if line.contains(SECTION_IMPORT_START) || line.contains(SECTION_TYPES_START) {
                reading_section = 0;
                continue;
            }

            if line.contains(SECTION_IMPORT_END) {
                reading_section = 2;
                continue;
            }

            if line.contains(SECTION_TYPES_END) {
                reading_section = 3;
                continue;
            }

            match reading_section {
                1 => section1.push(line),
                2 => section2.push(line),
                3 => section3.push(line),
                _ => (),
            }
        }

        // Read Section 1

        (Some(section1), Some(section2), Some(section3))
    }

    fn write_section<T: Write>(section: Option<Vec<String>>, buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        if section.is_none() {
            return Ok(());
        }

        let section = section.unwrap();
        for line in section {
            writeln!(buf_writer, "{}", line)?;
        }
        Ok(())
    }
}
