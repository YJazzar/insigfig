use crate::exporter::TSItem;
use crate::files::path_relative_from;
use crate::Exporter;
use std::io::BufWriter;
use std::io::Write;
use std::path::Path;

impl Exporter {
    // Weird name, but basically translates ts_item imports into actual imports in typescript
    pub fn export_imports<T: Write>(ts_item: &TSItem, buf_writer: &mut BufWriter<T>) -> Result<(), std::io::Error> {
        for import in &ts_item.imports {
            let relative_path = Exporter::get_relative_path(&ts_item.ts_path, &import.0);
            writeln!(buf_writer, "import {{ {} }} from \"{}\";", import.1, relative_path)?;
        }
        Ok(())
    }

    fn get_relative_path(ts_path: &Path, dest_path: &Path) -> String {
        let mut cloned_paths = (ts_path.to_path_buf(), dest_path.to_path_buf());
        cloned_paths.0.pop();
        cloned_paths.1.pop();

        let rel_path = path_relative_from(&cloned_paths.0, &cloned_paths.1)
            .unwrap_or_else(|| panic!("Relative path returned was for the import {:?}", dest_path));
        let rel_path = rel_path.into_os_string().into_string().unwrap();

        // Clean up bad slashes
        let rel_path = rel_path.replace(r"\\", "/");
        let rel_path = rel_path.replace('\\', "/");

        // Append the file name (since they were stripped earlier with pop())
        let file_name = dest_path.file_name().unwrap().to_str().unwrap();
        let file_name = &file_name[..file_name.len() - 3]; // remove the ".ts"

        return format!("./{}/{}", rel_path, file_name).replace(r"//", "/");
    }
}
