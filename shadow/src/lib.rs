use crate::exporter::Exporter;
use chrono::offset::Local;
use chrono::DateTime;
use log::LevelFilter;
use std::fs::{self};
use std::path::Path;
use std::time::SystemTime;

mod files;
mod lexer;
mod parser;
mod token;
mod exporter;
mod transformer;
mod rs_ts_types;

// re-export the macro tag
pub use rs_ts_derive::create_shadow;

use lexer::Lexer;
use parser::Parser;
use transformer::Transformer;
// use exporter::Exporter;


#[derive(Debug)]
pub struct Config<'a> {
    pub src_dir: &'a Path,
    pub output_dir: &'a Path, // TODO: build.rs doesn't actually have a correct output_dir
}

pub fn start(config: Config) {
    let system_time = SystemTime::now();
    let date_time: DateTime<Local> = system_time.into();

    // let log_file_name = format!("logs/build__{}.log", date_time.format("%I-%M-%S%P"));
    let log_file_name = "logs/build__cumulative.log";
    fs::create_dir_all("logs/").expect("Failed to create logs folder");
    simple_logging::log_to_file(log_file_name, LevelFilter::Trace).expect("Failed to initialize logger");

    let formatted_dt = format!("{}", date_time.format("%d/%m/%Y %T"));
    log::info!("Starting shadow build (very sneaky ik)");
    log::info!("Current time: {}", formatted_dt);

    log::info!("Source folder: {:#?}", config.src_dir);
    log::info!("Output folder: {:#?}", config.output_dir);
    log::info!("-------------------------------------------------------------");

    let mut lexer = Lexer::new();
    let mut parser = Parser::new();

    // Tokenize all of the files
    match files::visit_dirs(Path::new(&config.src_dir), &mut |file_path| {
        // Tokenize the current file
        let (file_path, moved_tokens) = lexer.process_file(file_path, true, false);
        parser.parse_tokenized_item(file_path, moved_tokens);
    }) {
        Ok(value) => log::info!("value: {:?}", value),
        Err(err) => log::error!("Error: {:#?}", err),
    };



    log::info!("Starting resolver");


    log::info!("total number of files: {}", parser.root_ast.len());
    log::info!("");
    log::info!("-------------------------------------------------------------");
    log::info!("");
    log::info!("Final AST: {:#?}", parser.root_ast);

    let ts_items = Transformer::convert_to_ts_item(parser.root_ast, &config);
    Exporter::export_all(ts_items);
}
