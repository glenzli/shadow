use rusqlite::params;
use shadow_domain::{AssetLocation, EntityId, Platform, RepresentationKind};

use crate::{Catalog, RegisterAsset, RegisteredAsset};

fn register(
    catalog: &mut Catalog,
    kind: RepresentationKind,
    native: &str,
    display: &str,
    now_ms: i64,
) -> RegisteredAsset {
    catalog
        .register_asset(&RegisterAsset {
            kind,
            location: AssetLocation::new(Platform::MacOs, native.as_bytes().to_vec(), display),
            byte_len: 4_096,
            modified_at_ms: Some(123),
            now_ms,
        })
        .expect("register synthetic original")
}

#[test]
fn neighborhood_matches_review_page_order_across_equal_paths() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    for (native, display) in [
        ("/synthetic/a.jpg", "/synthetic/a.jpg"),
        ("/synthetic/b1.jpg", "/synthetic/b.jpg"),
        ("/synthetic/b2.jpg", "/synthetic/b.jpg"),
        ("/synthetic/e.jpg", "/synthetic/e.jpg"),
    ] {
        register(
            &mut catalog,
            RepresentationKind::OriginalRaster,
            native,
            display,
            100,
        );
    }
    let page = catalog.review_page(None, 16).expect("Review page");
    let items = &page.items;
    assert_eq!(items.len(), 4);
    for (index, anchor) in items.iter().enumerate() {
        let window = catalog
            .review_neighborhood(anchor.photo_id, anchor.representation_id, 1)
            .expect("Review neighborhood");
        assert_eq!(
            window,
            items[index.saturating_sub(1)..(index + 2).min(items.len())]
        );
    }
    assert!(
        catalog
            .review_neighborhood(items[0].photo_id, items[1].representation_id, 1)
            .unwrap()
            .is_empty()
    );
}

#[test]
fn neighborhood_requires_the_current_preferred_online_original() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    let raw = register(
        &mut catalog,
        RepresentationKind::OriginalRaw,
        "/synthetic/older.dng",
        "/synthetic/older.dng",
        100,
    );
    let companion = register(
        &mut catalog,
        RepresentationKind::OriginalRaster,
        "/synthetic/c.jpg",
        "/synthetic/c.jpg",
        200,
    );
    catalog
        .connection
        .execute(
            "UPDATE representations SET photo_id = ?1 WHERE id = ?2",
            params![
                raw.photo_id.as_bytes().as_slice(),
                companion.representation_id.as_bytes().as_slice()
            ],
        )
        .expect("attach a newer raster companion");
    let moved = register(
        &mut catalog,
        RepresentationKind::OriginalRaw,
        "/synthetic/d.dng",
        "/synthetic/d.dng",
        200,
    );
    catalog
        .connection
        .execute(
            "UPDATE locations SET representation_id = ?1 WHERE representation_id = ?2",
            params![
                raw.representation_id.as_bytes().as_slice(),
                moved.representation_id.as_bytes().as_slice()
            ],
        )
        .expect("attach the newest location to the RAW");

    let window = catalog
        .review_neighborhood(raw.photo_id, raw.representation_id, 1)
        .expect("RAW neighborhood");
    assert_eq!(window.len(), 1);
    assert_eq!(window[0].location.display_path, "/synthetic/d.dng");
    assert!(
        catalog
            .review_neighborhood(raw.photo_id, companion.representation_id, 1)
            .unwrap()
            .is_empty()
    );
    catalog
        .connection
        .execute(
            "UPDATE locations SET status = 'offline' WHERE representation_id = ?1",
            [raw.representation_id.as_bytes().as_slice()],
        )
        .expect("mark all RAW locations offline");
    assert!(
        catalog
            .review_neighborhood(raw.photo_id, raw.representation_id, 1)
            .unwrap()
            .is_empty()
    );
    let raster = catalog
        .review_neighborhood(raw.photo_id, companion.representation_id, 0)
        .unwrap();
    assert_eq!(raster.len(), 1);
    assert_eq!(raster[0].location.display_path, "/synthetic/c.jpg");
    catalog
        .connection
        .execute(
            "UPDATE photos SET lifecycle_state = 'archived' WHERE id = ?1",
            [raw.photo_id.as_bytes().as_slice()],
        )
        .expect("archive the anchor");
    assert!(
        catalog
            .review_neighborhood(raw.photo_id, companion.representation_id, 1)
            .unwrap()
            .is_empty()
    );
}

#[test]
fn existing_catalog_gains_the_path_index_without_changing_photo_or_schema_identity() {
    let directory = tempfile::tempdir().expect("temporary catalog directory");
    let path = directory.path().join("catalog.sqlite");
    let mut catalog = Catalog::open(&path).expect("catalog");
    catalog
        .connection
        .execute_batch("DROP INDEX locations_review_path_idx")
        .expect("prior index layout");
    let anchor = register(
        &mut catalog,
        RepresentationKind::OriginalRaster,
        "/synthetic/a.jpg",
        "/synthetic/a.jpg",
        100,
    );
    let version = catalog.schema_version().unwrap();
    drop(catalog);

    let reopened = Catalog::open(&path).expect("reopen earlier layout");
    let items = reopened
        .review_neighborhood(anchor.photo_id, anchor.representation_id, 1)
        .expect("indexed lookup");
    assert_eq!(reopened.schema_version().unwrap(), version);
    assert_eq!(reopened.stats().unwrap().photos, 1);
    assert_eq!(items[0].photo_id, anchor.photo_id);
    assert_eq!(items[0].representation_id, anchor.representation_id);
}
