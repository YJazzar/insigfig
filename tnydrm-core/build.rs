use std::env;
use std::path::{Path, PathBuf};
use shadow;


fn main() {
    println!("cargo:rerun-if-changed=src/");

    let out_dir = env::var_os("OUT_DIR").unwrap();

    let config = shadow::Config {
        src_dir:  &[env::current_dir().unwrap().to_str().unwrap(), "src"].iter().collect::<PathBuf>(),
        // output_dir: &Path::new(&out_dir).join("hello.rs"), // Gets path to the debug folder
        output_dir: &[env::current_dir().unwrap().to_str().unwrap(), "exports"].iter().collect::<PathBuf>(),
    };

    shadow::start(config);
}
