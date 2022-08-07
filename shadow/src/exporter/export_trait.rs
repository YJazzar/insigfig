use crate::parser::parser_types::*;
use crate::Exporter;
use std::io::BufWriter;
use std::io::Write;

impl Exporter {
    pub fn export_trait<T: Write>(_node: &Trait, _buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        log::error!("Can't yet export trait blocks!!");
        return Ok(());
    }
}
