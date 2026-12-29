fn main() {
    let macos = std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos");
    cxx_build::bridge("src/lib.rs")
        .std("c++20")
        .compile("shadow-desktop-bridge-cxx");
    if macos {
        cxx_build::bridge("src/subject_mask_runtime/vision.rs")
            .std("c++20")
            .include("src")
            .file("src/subject_mask_runtime/vision.mm")
            .flag("-fobjc-arc")
            .compile("shadow-desktop-vision");
        for framework in ["Foundation", "Vision", "CoreVideo"] {
            println!("cargo:rustc-link-lib=framework={framework}");
        }
        for path in ["vision.rs", "vision.hpp", "vision.mm"] {
            println!("cargo:rerun-if-changed=src/subject_mask_runtime/{path}");
        }
    }
    println!("cargo:rerun-if-changed=src/lib.rs");
}
