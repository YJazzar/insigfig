use crate::rs_ts_types::extract_full_ts_type;
use crate::parser::parser_types::*;
use std::io::Write;
use std::io::BufWriter;
use crate::Exporter;

impl Exporter {
    pub fn export_struct<T: Write>(node: &Struct, buf_writer: &mut BufWriter<T>)  -> Result<(), std::io::Error> {
        writeln!(buf_writer, "export interface {} {{", node.name)?;

        // Export all members
        for member in &node.members {
            Exporter::export_struct_member(&member, buf_writer)?;
        }

        writeln!(buf_writer, "}}")?;
        return Ok(());
    }

    fn export_struct_member<T: Write>(node: &Variable, buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        let member_type = extract_full_ts_type(node.expected_type.type_name.to_owned());

        writeln!(buf_writer, "\t{}: {},", node.name, member_type)?;
        return Ok(());
    }
}
