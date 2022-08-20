use std::fs::{self};
use std::io;
use std::path::Path;
use std::path::PathBuf;

use crate::parser::Parser;

// one possible implementation of walking a directory only visiting files
pub fn visit_dirs(dir: &Path, parser: &mut Parser) -> io::Result<()> {
    if dir.is_dir() {
        for entry in fs::read_dir(dir)? {
            log::info!("found DirEntry: {:?}", entry);
            let entry = entry?;
            let path = entry.path();
            
            if path.is_dir() && !should_ignore_dir(&path) {
                visit_dirs(&path, parser)?;
                continue;
            } 
            
            if should_read_file(&path) {
                parser.next_file(entry);
                continue;
            }
        }
    }
    Ok(())
}

fn should_ignore_dir(path: &PathBuf) -> bool {
    if path.ends_with(".git") {
        return true;
    }

    if path.ends_with("target") {
        return true;
    }

    return false;
}

fn should_read_file(path: &PathBuf) -> bool {
    match path.extension() {
        Some(extension) if extension == "rs" => return true,
        _ => return false,
    }

    // return path.extension().unwrap() == "rs";
}

// pub fn direntry_to_string(path: &DirEntry) -> String {
//     path_to_string(&path.path())
// }

// pub fn path_to_string(path: &dyn AsRef<Path>) -> String {
//     path.as_ref().to_path_buf().into_os_string().into_string().unwrap()
// }

// This routine is adapted from the *old* Path's `path_relative_from`
// function, which works differently from the new `relative_from` function.
// In particular, this handles the case on unix where both paths are
// absolute but with only the root as the common directory.
// pub fn path_relative_from(base: &Path, path: &Path) -> Option<PathBuf> {
//     use std::path::Component;

//     if path.is_absolute() != base.is_absolute() {
//         if path.is_absolute() {
//             Some(PathBuf::from(path))
//         } else {
//             None
//         }
//     } else {
//         let mut ita = path.components();
//         let mut itb = base.components();
//         let mut comps: Vec<Component> = vec![];
//         loop {
//             match (ita.next(), itb.next()) {
//                 (None, None) => break,
//                 (Some(a), None) => {
//                     comps.push(a);
//                     comps.extend(ita.by_ref());
//                     break;
//                 }
//                 (None, _) => comps.push(Component::ParentDir),
//                 (Some(a), Some(b)) if comps.is_empty() && a == b => (),
//                 (Some(a), Some(b)) if b == Component::CurDir => comps.push(a),
//                 (Some(_), Some(b)) if b == Component::ParentDir => return None,
//                 (Some(a), Some(_)) => {
//                     comps.push(Component::ParentDir);
//                     for _ in itb {
//                         comps.push(Component::ParentDir);
//                     }
//                     comps.push(a);
//                     comps.extend(ita.by_ref());
//                     break;
//                 }
//             }
//         }
//         Some(comps.iter().map(|c| c.as_os_str()).collect())
//     }
// }
