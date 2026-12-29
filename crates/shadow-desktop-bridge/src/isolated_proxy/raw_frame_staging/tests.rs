use std::{fs, io::Write as _};

use uuid::Uuid;

use super::{PROTOCOL, open_staged_frame};

const SAMPLE_SHA256: &str = "fe836c2f2358e0e032c4fde74500d9a30d484e5d106098dac748dcd9b599cff2";

struct FixtureRoot(std::path::PathBuf);

impl FixtureRoot {
    fn new() -> Self {
        let path =
            std::env::temp_dir().join(format!("shadow-raw-frame-staging-test-{}", Uuid::now_v7()));
        fs::create_dir(&path).expect("fixture root");
        Self(path)
    }

    fn path(&self) -> &std::path::Path {
        &self.0
    }
}

impl Drop for FixtureRoot {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn write_fixture(root: &std::path::Path, extra: &str) -> std::path::PathBuf {
    let manifest_path = root.join("frame.shadowrawi");
    let sample_path = root.join("frame.shadowrawi.u16le");
    fs::write(&sample_path, [0_u8, 1, 2, 3].repeat(8)).expect("sample fixture");
    let manifest = format!(
        "{PROTOCOL} descriptor_contract=active-camera-colour-response-20260822.1 width=4 height=4 cfa=RGGB black=64,64,64,64 white=16383,16383,16383,16383 linear_response=15100,15101,15102,15103 has_linear_response=1 orientation=0 bits_per_sample=14 as_shot_neutral=1,1,1,1 camera_to_xyz_d50=1,0,0,0,1,0,0,0,1 xyz_to_camera_d65=- camera_to_linear_srgb_d65=- pending_dng_opcode_bytes=0,0,0 provider_id_hex=736861646f772e746573742e726177 provider_version_hex=7631 sample_bytes=32{extra}\n"
    );
    fs::write(&manifest_path, manifest).expect("manifest fixture");
    manifest_path
}

#[test]
fn opens_one_strict_owner_only_descriptor_and_exact_sample_handle() {
    let root = FixtureRoot::new();
    let manifest_path = write_fixture(root.path(), "");

    let (sample_path, mut sample, descriptor) = open_staged_frame(&manifest_path).unwrap();

    assert_eq!(sample_path, root.path().join("frame.shadowrawi.u16le"));
    assert_eq!(descriptor.width, 4);
    assert_eq!(descriptor.height, 4);
    assert_eq!(descriptor.cfa, "RGGB");
    assert_eq!(descriptor.black_levels, [64; 4]);
    assert_eq!(descriptor.white_levels, [16_383; 4]);
    assert_eq!(
        descriptor.linear_response_limits,
        [15_100, 15_101, 15_102, 15_103]
    );
    assert!(descriptor.has_linear_response_limits);
    assert_eq!(descriptor.orientation, 0);
    assert_eq!(descriptor.bits_per_sample, 14);
    assert_eq!(descriptor.as_shot_neutral, [1.0; 4]);
    assert_eq!(
        descriptor.camera_to_xyz_d50,
        Some([1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0])
    );
    assert_eq!(descriptor.xyz_to_camera_d65, None);
    assert_eq!(descriptor.camera_to_linear_srgb_d65, None);
    assert_eq!(descriptor.pending_dng_opcode_bytes, [0; 3]);
    assert_eq!(descriptor.sample_bytes, 32);
    assert_eq!(descriptor.decoded_samples_sha256, SAMPLE_SHA256);
    assert_eq!(descriptor.decoder_provider_id, "shadow.test.raw");
    assert_eq!(descriptor.decoder_provider_version, "v1");
    let mut bytes = Vec::new();
    std::io::Read::read_to_end(&mut sample, &mut bytes).unwrap();
    assert_eq!(bytes, [0_u8, 1, 2, 3].repeat(8));

    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt as _;

        assert_eq!(
            fs::metadata(&manifest_path).unwrap().permissions().mode() & 0o777,
            0o600
        );
        assert_eq!(
            fs::metadata(&sample_path).unwrap().permissions().mode() & 0o777,
            0o600
        );
    }
}

#[test]
fn retains_distinct_cfa_white_levels_for_lossless_interchange() {
    let root = FixtureRoot::new();
    let manifest_path = write_fixture(root.path(), "");
    let manifest = fs::read_to_string(&manifest_path).unwrap().replace(
        "white=16383,16383,16383,16383",
        "white=16383,16200,16100,16000",
    );
    fs::write(&manifest_path, manifest).unwrap();

    let (_, _, descriptor) = open_staged_frame(&manifest_path).unwrap();

    assert_eq!(descriptor.white_levels, [16_383, 16_200, 16_100, 16_000]);
}

#[test]
fn rejects_additive_or_duplicate_manifest_fields() {
    let root = FixtureRoot::new();
    let manifest_path = write_fixture(root.path(), " unexpected=value");
    assert!(open_staged_frame(&manifest_path).is_err());

    let mut manifest = fs::OpenOptions::new()
        .append(true)
        .open(&manifest_path)
        .unwrap();
    writeln!(manifest, "width=4").unwrap();
    assert!(open_staged_frame(&manifest_path).is_err());
}

#[cfg(unix)]
#[test]
fn edit_handoff_accepts_one_exact_frame_and_discards_changed_router_or_samples() {
    use std::os::unix::fs::PermissionsExt as _;

    use super::EditRawFrameHandoff;

    let root = FixtureRoot::new();
    let helper = root.path().join("local-helper");
    let source = root.path().join("source.nef");
    let other_source = root.path().join("other.nef");
    let stage_root = root.path().join("staging");
    let fixture = write_fixture(root.path(), "");
    fs::rename(&fixture, source.with_extension("nef.descriptor")).unwrap();
    fs::rename(
        root.path().join("frame.shadowrawi.u16le"),
        source.with_extension("nef.samples"),
    )
    .unwrap();
    fs::write(&source, b"source A").unwrap();
    fs::write(&other_source, b"source B").unwrap();
    let router_file = helper.with_extension("router");
    let router_a = "726f757465723d313b707269766174653d61";
    let router_b = "726f757465723d313b707269766174653d62";
    fs::write(&router_file, router_a).unwrap();
    fs::write(
        &helper,
        format!(
            r#"#!/bin/sh
router=$(cat "$0.router")
if [ "$1" = "provider-inventory" ]; then
    printf 'shadow-provider-host-v1 provider-inventory 1 %s\n' "$router"
    exit
fi
[ "$1" = "raw-frame-staging" ] && [ "$SHADOW_RAW_FRAME_ROUTER_IDENTITY" = "1" ] || exit 2
cp "$2.descriptor" "$3" && cp "$2.samples" "$3.u16le" || exit 3
printf '{PROTOCOL} raw-frame-staging %s 4 4 32 %s\n' "$4" "$router"
"#
        ),
    )
    .unwrap();
    fs::set_permissions(&helper, fs::Permissions::from_mode(0o700)).unwrap();

    let handoff = EditRawFrameHandoff::default();
    let prepare = || {
        handoff
            .prepare_preview(&helper, &stage_root, &source, |manifest| {
                Ok(manifest.to_path_buf())
            })
            .unwrap()
    };
    let first = prepare();
    assert!(first.is_file());
    assert!(handoff.take_for_detail(&helper, &other_source).is_none());
    let detail = handoff.take_for_detail(&helper, &source).unwrap();
    assert_eq!(detail.manifest_path(), first);
    assert!(handoff.take_for_detail(&helper, &source).is_none());
    drop(detail);
    assert!(!first.exists());

    let changed_router = prepare();
    fs::write(&router_file, router_b).unwrap();
    assert!(handoff.take_for_detail(&helper, &source).is_none());
    assert!(!changed_router.exists());

    let corrupt = prepare();
    fs::write(corrupt.with_extension("shadowrawi.u16le"), [8_u8; 32]).unwrap();
    assert!(handoff.take_for_detail(&helper, &source).is_none());
    assert!(!corrupt.exists());
}
