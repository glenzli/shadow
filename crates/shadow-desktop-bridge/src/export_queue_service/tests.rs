use super::*;

#[test]
fn settings_snapshot_must_be_a_single_json_object() {
    let normalized = OutputSet::parse(r#"{ "quality": 92, "format": "jpeg" }"#)
        .expect("object settings are accepted")
        .snapshot();
    let value: serde_json::Value =
        serde_json::from_str(&normalized).expect("normalized settings remain JSON");
    assert_eq!(value["quality"], 92);
    assert!(OutputSet::parse("[]").is_err());
    assert!(OutputSet::parse("not json").is_err());
}

#[test]
fn raw_dng_execution_requires_the_frozen_dng_format() {
    ensure_raw_dng_settings(r#"{"schema":"test","format":"dng"}"#)
        .expect("DNG settings are accepted");
    assert!(ensure_raw_dng_settings(r#"{"format":"jpeg"}"#).is_err());
    assert!(ensure_raw_dng_settings("[]").is_err());
}

const MIXED: &str = r#"{
    "schema":"shadow-output-set-20261227.1",
    "outputs":[{"schema":"shadow-output-recipe-20260830.1","format":"jpeg","quality":76},
               {"schema":"shadow-output-recipe-20260830.1","format":"dng"}]
}"#;

fn target(directory: &std::path::Path, photo: &str, filename: &str) -> ffi::FfiDurableExportTarget {
    ffi::FfiDurableExportTarget {
        recipe_commit_id: String::new(),
        representation_id: String::new(),
        photo_id: photo.into(),
        source_path: directory.join("camera.nef").display().to_string(),
        output_path: crate::native_path_ffi::location_to_ffi(&shadow_native_path::native_location(
            &directory.join(filename),
        ))
        .unwrap(),
    }
}

#[test]
fn rejects_partial_cross_photo_misordered_and_pinned_raw_groups() {
    let folder = tempfile::tempdir().unwrap();
    let make = |photo, filename| target(folder.path(), photo, filename);
    let set = OutputSet::parse(MIXED).unwrap();
    assert!(set.destinations(&[make("p", "small.jpg")]).is_err());
    assert!(
        set.destinations(&[make("p", "a.jpg"), make("q", "a.dng")])
            .is_err()
    );
    assert!(
        set.destinations(&[make("p", "a.dng"), make("p", "a.jpg")])
            .is_err()
    );
    let mut pair = [make("p", "a.jpg"), make("p", "a.dng")];
    pair[1].source_path.push('x');
    assert!(set.destinations(&pair).is_err());
    pair[1].source_path.pop();
    pair[1].recipe_commit_id = "version".into();
    assert!(set.destinations(&pair).is_err());
    pair[0].recipe_commit_id = "version".into();
    assert!(set.destinations(&pair).is_err());
    assert!(
        set.destinations(&[
            make("p", "a.jpg"),
            make("p", "a.dng"),
            make("q", "b.jpg"),
            make("q", "a.dng"),
        ])
        .is_err()
    );
    assert!(
        set.destinations(&[
            make("p", "a.jpg"),
            make("p", "a.dng"),
            make("p", "b.jpg"),
            make("p", "b.dng"),
        ])
        .is_err()
    );
    for invalid in [
        r#"{"outputs":[]}"#,
        r#"{"schema":"shadow-output-set-20261227.1"}"#,
        r#"{"schema":"shadow-output-set-20261227.1","outputs":[]}"#,
        r#"{"schema":"shadow-output-set-20261227.1","outputs":[{},null]}"#,
    ] {
        assert!(OutputSet::parse(invalid).is_err());
    }
    assert!(OutputSet::parse(&MIXED.replace("20261227", "20991231")).is_err());
}

#[test]
fn mixed_job_recovers_the_same_output_and_rejects_mutated_claims() {
    let fixture = tempfile::tempdir().unwrap();
    let root = fixture.path();
    let open =
        || crate::open_desktop_session_at(&root.join("queue.sqlite"), &root.join("cache")).unwrap();
    let session = open();
    let source = root.join("camera.nef");
    std::fs::write(&source, b"queue identity fixture; no decoder needed").unwrap();
    let fingerprint = fingerprint_source(&source).unwrap();
    let registered = session
        .catalog
        .register_asset(&shadow_catalog::RegisterAsset {
            kind: shadow_domain::RepresentationKind::OriginalRaw,
            location: shadow_native_path::native_location(&source),
            byte_len: fingerprint.byte_len,
            modified_at_ms: fingerprint.modified_at_ms,
            now_ms: 1,
        })
        .unwrap();
    let photo = registered.photo_id.to_string();
    let job = session
        .enqueue_durable_export_job(
            vec![
                target(root, &photo, "proof.jpg"),
                target(root, &photo, "original.dng"),
            ],
            MIXED,
        )
        .unwrap();
    assert_eq!(job.item_count, 2);
    assert_eq!(
        session
            .catalog
            .recipe_commits(registered.photo_id)
            .unwrap()
            .len(),
        1
    );
    let first = session.claim_next_durable_export_item().unwrap();
    assert_eq!(first.job_id, job.job_id);
    assert!(ensure_raw_dng_settings(&first.settings_json).is_err());
    let jpeg: serde_json::Value = serde_json::from_str(&first.settings_json).unwrap();
    assert_eq!(jpeg["quality"], 76);
    session.begin_durable_export_render(&first.item_id).unwrap();
    let mut raster_run = new_durable_export_raster_run();
    assert!(raster_run.prepare(&session, &first, 16).is_err());
    session
        .export_queue
        .fail(
            parse_item_id(&first.item_id).unwrap(),
            ExportItemState::Rendering,
            "test_render_failure",
            "one failed output",
            false,
        )
        .unwrap();
    let interrupted = session.claim_next_durable_export_item().unwrap();
    assert_eq!(interrupted.recipe_commit_id, first.recipe_commit_id);
    assert_eq!(
        interrupted.recipe_snapshot_digest,
        first.recipe_snapshot_digest
    );
    assert_eq!(interrupted.representation_id, first.representation_id);
    drop(session);

    let session = open();
    let recovery = session.recover_durable_export_queue().unwrap();
    assert_eq!(recovery.requeued_items, 1);
    let mut resumed = session.claim_next_durable_export_item().unwrap();
    assert_eq!(resumed.item_id, interrupted.item_id);
    assert_eq!(resumed.job_id, job.job_id);
    assert_eq!(resumed.settings_json, interrupted.settings_json);
    ensure_raw_dng_settings(&resumed.settings_json).unwrap();
    session.export_queue.persisted_item(&resumed).unwrap();
    resumed.source_path.push('x');
    assert!(session.export_queue.persisted_item(&resumed).is_err());
    resumed.source_path = interrupted.source_path;
    resumed.representation_id.push('x');
    assert!(session.export_queue.persisted_item(&resumed).is_err());
    resumed.representation_id = interrupted.representation_id;
    resumed.settings_json.clone_from(&first.settings_json);
    assert!(session.export_queue.persisted_item(&resumed).is_err());
    resumed.settings_json = interrupted.settings_json;
    resumed.output_path = first.output_path;
    assert!(session.export_queue.persisted_item(&resumed).is_err());
    resumed.output_path = interrupted.output_path;
    resumed.recipe_commit_id.clear();
    assert!(session.export_queue.persisted_item(&resumed).is_err());
}

#[test]
fn raster_run_shares_compatible_outputs_and_checks_the_source_on_reuse() {
    let fixture = tempfile::tempdir().unwrap();
    let root = fixture.path();
    let source = root.join("source.png");
    image::RgbImage::from_pixel(8, 6, image::Rgb([31, 115, 207]))
        .save(&source)
        .unwrap();
    let session =
        crate::open_desktop_session_at(&root.join("catalog.sqlite"), &root.join("cache")).unwrap();
    let fingerprint = fingerprint_source(&source).unwrap();
    let registered = session
        .catalog
        .register_asset(&shadow_catalog::RegisterAsset {
            kind: shadow_domain::RepresentationKind::OriginalRaster,
            location: shadow_native_path::native_location(&source),
            byte_len: fingerprint.byte_len,
            modified_at_ms: fingerprint.modified_at_ms,
            now_ms: 1,
        })
        .unwrap();
    let photo = registered.photo_id.to_string();
    let targets = ["master.tiff", "proof.jpg", "full.png", "other.png"]
        .into_iter()
        .map(|filename| {
            let mut target = target(root, &photo, filename);
            target.source_path = source.display().to_string();
            target
        })
        .collect();
    let settings = r#"{
        "schema":"shadow-output-set-20261227.1",
        "outputs":[{"schema":"shadow-output-recipe-20260830.1","format":"tiff","bitDepth":16},
                   {"schema":"shadow-output-recipe-20260830.1","format":"jpeg"},
                   {"schema":"shadow-output-recipe-20260830.1","format":"png"},
                   {"schema":"shadow-output-recipe-20260830.1","format":"png"}]
    }"#;
    session
        .enqueue_durable_export_job(targets, settings)
        .unwrap();
    let claim = || {
        let item = session.claim_next_durable_export_item().unwrap();
        session.begin_durable_export_render(&item.item_id).unwrap();
        item
    };
    let complete = |item: &ffi::FfiDurableExportItem, format| {
        session
            .begin_durable_export_encoding(&item.item_id)
            .unwrap();
        session.begin_durable_export_write(&item.item_id).unwrap();
        session
            .record_durable_export_publication(
                &item.item_id,
                item.attempt_count,
                format,
                1,
                &[1; 32],
                "{}",
            )
            .unwrap();
        session
            .finish_durable_export_publication(&item.item_id, item.attempt_count)
            .unwrap();
    };

    let mut run = new_durable_export_raster_run();
    let tiff = claim();
    let rgb16 = run.prepare(&session, &tiff, 16).unwrap();
    assert_eq!(rgb16.pixels().samples16.len(), 8 * 6 * 3);
    assert!(rgb16.pixels().bytes.is_empty());
    drop(rgb16);
    complete(&tiff, "tiff");

    let jpeg = claim();
    let rgb8 = run.prepare(&session, &jpeg, 8).unwrap();
    assert_eq!(rgb8.pixels().bytes.len(), 8 * 6 * 3);
    assert!(rgb8.pixels().samples16.is_empty());
    complete(&jpeg, "jpeg");

    let png = claim();
    let png_pixels = run.prepare(&session, &png, 8).unwrap();
    // Holding both objects rules out allocator address reuse after a second render.
    assert!(std::ptr::eq(rgb8.pixels(), png_pixels.pixels()));
    complete(&png, "png");

    let stale = claim();
    std::fs::write(&source, b"changed source").unwrap();
    assert_eq!(
        run.prepare(&session, &stale, 8).unwrap_err().to_string(),
        SOURCE_CHANGED
    );
}

#[test]
fn export_target_requires_complete_absolute_identity() {
    let output_path = std::env::temp_dir().join("shadow-durable-export-test.jpg");
    let valid = ffi::FfiDurableExportTarget {
        recipe_commit_id: String::new(),
        representation_id: String::new(),
        photo_id: "photo-id".into(),
        source_path: "/source/raw.nef".into(),
        output_path: crate::native_path_ffi::location_to_ffi(&shadow_native_path::native_location(
            &output_path,
        ))
        .expect("project absolute output path"),
    };
    validate_export_target(&valid).expect("absolute target is valid");

    let invalid = ffi::FfiDurableExportTarget {
        recipe_commit_id: String::new(),
        representation_id: String::new(),
        photo_id: "photo-id".into(),
        source_path: "/source/raw.nef".into(),
        output_path: crate::native_path_ffi::location_to_ffi(&shadow_native_path::native_location(
            std::path::Path::new("relative.jpg"),
        ))
        .expect("project relative output path"),
    };
    assert!(validate_export_target(&invalid).is_err());

    let (platform, unix_bytes, windows_units) = match shadow_native_path::current_platform() {
        shadow_domain::Platform::Windows => (
            ffi::FfiNativePathPlatform::OtherUnix,
            vec![b'/', b't', b'm', b'p', b'/', b'o', b'u', b't'],
            Vec::new(),
        ),
        shadow_domain::Platform::MacOs | shadow_domain::Platform::OtherUnix => (
            ffi::FfiNativePathPlatform::Windows,
            Vec::new(),
            vec![
                b'C'.into(),
                b':'.into(),
                b'\\'.into(),
                b'o'.into(),
                b'u'.into(),
                b't'.into(),
            ],
        ),
    };
    let foreign = ffi::FfiDurableExportTarget {
        recipe_commit_id: String::new(),
        representation_id: String::new(),
        photo_id: "photo-id".into(),
        source_path: "/source/raw.nef".into(),
        output_path: ffi::FfiNativePath {
            platform,
            unix_bytes,
            windows_units,
            display_path: "/display/is/not/reopen-identity.jpg".into(),
        },
    };
    assert!(validate_export_target(&foreign).is_err());
}
