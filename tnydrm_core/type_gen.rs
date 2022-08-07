use shadow;
use std::env;
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-changed=src/");

    let config = shadow::Config {
        src_dir: &[
            env::current_dir().unwrap().to_str().unwrap(),
            "src",
            "types",
        ]
        .iter()
        .collect::<PathBuf>(),
        // output_dir: &Path::new(&out_dir).join("hello.rs"), // Gets path to the debug folder
        output_dir: &[env::current_dir().unwrap().to_str().unwrap(), "exports"]
            .iter()
            .collect::<PathBuf>(),
    };

    shadow::start(config);
}
