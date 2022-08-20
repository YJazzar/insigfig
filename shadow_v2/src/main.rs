extern crate syn;

use chrono::offset::Local;
use chrono::DateTime;
use log::LevelFilter;
use std::env;
use std::fs::{self};
use std::path::{Path, PathBuf};
use std::time::SystemTime;

use crate::parser::Parser;

mod files;
mod parser;
mod types;

#[derive(Debug)]
pub struct Config {
    pub src_dir: PathBuf,
    pub output_dir: PathBuf, // TODO: build.rs doesn't actually have a correct output_dir
}

fn main() {
    let config = get_config();
    start(config);
}

pub fn get_config() -> Config {
    Config {
        // src_dir: &[env::current_dir().unwrap().to_str().unwrap(), ]
        src_dir: [env::current_dir().unwrap().to_str().unwrap()].iter().collect::<PathBuf>(),
        output_dir: [env::current_dir().unwrap().to_str().unwrap(), "exports"]
            .iter()
            .collect::<PathBuf>(),
    }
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

    log::info!("Source directory: {:#?}", config.src_dir);
    log::info!("Output directory: {:#?}", config.output_dir);
    log::info!("-------------------------------------------------------------");

    let mut parser = Parser::new();

    // Parse all the files:
    match files::visit_dirs(Path::new(&config.src_dir), &mut parser) {
        Ok(value) => log::info!("value: {:?}", value),
        Err(err) => log::error!("Error: {:#?}", err),
    };

    log::info!("Starting resolver");

    // log::info!("total number of files: {}", parser.root_ast.len());
    log::info!("");
    log::info!("-------------------------------------------------------------");
    log::info!("");
    // log::info!("Final AST: {:#?}", parser.root_ast);

    // let ts_items = Transformer::convert_to_ts_item(parser.root_ast, &config);
    // Exporter::export_all(ts_items);
}
