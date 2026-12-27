use std::time::Instant;

use shadow_domain::{AssetLocation, EntityId, Platform, RepresentationKind};

use super::{ReviewCountCache, database_revision, query_count};
use crate::{Catalog, RegisterAsset, RegisteredAsset};

fn add_photo(catalog: &mut Catalog, index: usize) -> RegisteredAsset {
    let path = format!("/synthetic/count-cache/{index:08}.jpg");
    catalog
        .register_asset(&RegisterAsset {
            kind: RepresentationKind::OriginalRaster,
            location: AssetLocation::new(Platform::MacOs, path.as_bytes().to_vec(), path),
            byte_len: 4_096,
            modified_at_ms: Some(123),
            now_ms: 100,
        })
        .expect("register synthetic photo")
}

#[test]
fn unchanged_catalog_reuses_one_exact_count_snapshot() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    assert_eq!(
        catalog
            .review_page(None, 1)
            .expect("empty page")
            .total_items,
        0
    );
    add_photo(&mut catalog, 0);
    add_photo(&mut catalog, 1);
    let first = catalog.review_page(None, 1).expect("first page");
    assert_eq!(first.total_items, 2);
    let snapshot = catalog.review_count.snapshot.get().expect("cached total");
    let second = catalog
        .review_page(first.next_cursor.as_ref(), 1)
        .expect("second page");
    assert_eq!(second.total_items, 2);
    assert_eq!(second.items.len(), 1);
    assert!(second.next_cursor.is_none());
    assert_eq!(
        catalog
            .review_count
            .snapshot
            .get()
            .expect("retained total")
            .revision,
        snapshot.revision
    );
    assert_eq!(query_count(&catalog.connection).expect("uncached total"), 2);
}

#[test]
fn local_source_and_lifecycle_writes_invalidate_total() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    let asset = add_photo(&mut catalog, 0);
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 1);
    catalog
        .connection
        .execute("UPDATE locations SET status = 'offline'", [])
        .expect("source offline");
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 0);
    catalog
        .connection
        .execute("UPDATE locations SET status = 'online'", [])
        .expect("source online");
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 1);
    catalog
        .connection
        .execute(
            "UPDATE photos SET lifecycle_state = 'trashed' WHERE id = ?1",
            [asset.photo_id.as_bytes().as_slice()],
        )
        .expect("trash photo");
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 0);
    add_photo(&mut catalog, 1);
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 1);
}

#[test]
fn external_commits_invalidate_total_on_reader_connection() {
    let directory = tempfile::tempdir().expect("temporary catalog");
    let path = directory.path().join("catalog.sqlite");
    let reader = Catalog::open(&path).expect("reader");
    let mut writer = Catalog::open(&path).expect("writer");
    let before = database_revision(&reader.connection).expect("revision");
    assert_eq!(reader.review_page(None, 1).unwrap().total_items, 0);
    add_photo(&mut writer, 0);
    let after = database_revision(&reader.connection).expect("revision");
    assert_eq!(before.local_changes, after.local_changes);
    assert_ne!(before.data_version, after.data_version);
    assert_eq!(reader.review_page(None, 1).unwrap().total_items, 1);
    writer
        .connection
        .execute("UPDATE locations SET status = 'offline'", [])
        .expect("external source removal");
    assert_eq!(reader.review_page(None, 1).unwrap().total_items, 0);
}

#[test]
fn rolled_back_counts_are_not_reused_after_transaction() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    add_photo(&mut catalog, 0);
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 1);
    catalog
        .connection
        .execute_batch("BEGIN; UPDATE photos SET lifecycle_state = 'archived';")
        .expect("transaction");
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 0);
    assert!(catalog.review_count.snapshot.get().is_none());
    let local_changes = catalog.connection.total_changes();
    catalog
        .connection
        .execute_batch("ROLLBACK")
        .expect("rollback");
    assert_eq!(catalog.connection.total_changes(), local_changes);
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 1);
}

#[test]
fn external_commit_during_wal_snapshot_is_visible_after_commit() {
    let directory = tempfile::tempdir().expect("temporary catalog");
    let path = directory.path().join("catalog.sqlite");
    let reader = Catalog::open(&path).expect("reader");
    let mut writer = Catalog::open(&path).expect("writer");
    add_photo(&mut writer, 0);
    assert_eq!(reader.review_count.count(&reader.connection).unwrap(), 1);
    reader.connection.execute_batch("BEGIN").expect("snapshot");
    assert_eq!(reader.review_count.count(&reader.connection).unwrap(), 1);
    add_photo(&mut writer, 1);
    assert_eq!(reader.review_count.count(&reader.connection).unwrap(), 1);
    assert!(reader.review_count.snapshot.get().is_none());
    reader
        .connection
        .execute_batch("COMMIT")
        .expect("release snapshot");
    assert_eq!(reader.review_count.count(&reader.connection).unwrap(), 2);
}

#[test]
fn same_connection_schema_change_does_not_return_stale_success() {
    let catalog = Catalog::open_in_memory().expect("catalog");
    assert_eq!(catalog.review_count.count(&catalog.connection).unwrap(), 0);
    let before = database_revision(&catalog.connection).expect("revision");
    catalog
        .connection
        .execute_batch("ALTER TABLE photos RENAME TO unavailable_photos")
        .expect("schema change");
    let after = database_revision(&catalog.connection).expect("revision");
    assert_eq!(before.local_changes, after.local_changes);
    assert_ne!(before.schema_version, after.schema_version);
    assert!(catalog.review_count.count(&catalog.connection).is_err());
    assert!(catalog.review_count.snapshot.get().is_none());
}

#[test]
#[ignore = "synthetic performance measurement; run explicitly with --ignored --nocapture"]
fn unchanged_review_count_benchmark() {
    let mut catalog = Catalog::open_in_memory().expect("catalog");
    for index in 0..20_000 {
        add_photo(&mut catalog, index);
    }
    let cache = ReviewCountCache::default();
    assert_eq!(cache.count(&catalog.connection).unwrap(), 20_000);
    let repetitions = 200;
    let start = Instant::now();
    for _ in 0..repetitions {
        std::hint::black_box(query_count(&catalog.connection).unwrap());
    }
    let uncached = start.elapsed();
    let start = Instant::now();
    for _ in 0..repetitions {
        std::hint::black_box(cache.count(&catalog.connection).unwrap());
    }
    let cached = start.elapsed();
    eprintln!(
        "Review exact total: 20_000 synthetic photos, {repetitions} reads; uncached={uncached:?}, unchanged-cache={cached:?}"
    );
}
