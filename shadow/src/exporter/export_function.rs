use crate::parser::parser_types::*;
use crate::rs_ts_types::extract_full_ts_type;
use crate::Exporter;
use std::io::BufWriter;
use std::io::Write;

impl Exporter {
    pub fn export_function<T: Write>(node: &Function, buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        log::error!("Exporting function {:?}", node);

        writeln!(
            buf_writer,
            "export function {}({}) {{",
            node.name,
            Exporter::format_parameters(&node.parameters)
        )?;
        writeln!(buf_writer, "}}")?;
        Ok(())
    }

    fn format_parameters(parameters: &Vec<Variable>) -> String {
        let mut output: Vec<String> = Vec::new();

        for param in parameters {
            output.push(format!(
                "{}: {}",
                param.name,
                extract_full_ts_type(param.expected_type.type_name.to_owned())
            ));
        }

        output.join(", ")
    }
}
